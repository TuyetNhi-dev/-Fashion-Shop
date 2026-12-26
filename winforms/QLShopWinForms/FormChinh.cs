using System.Drawing;
using System.Windows.Forms;

namespace QLShopWinForms;

/// <summary>Form chính: menu và nội dung đổi theo vai trò. Đăng xuất trả DialogResult.Retry.</summary>
public sealed class FormChinh : Form
{
    private static readonly Color MauNen = Color.FromArgb(45, 45, 48);
    private static readonly Color MauChon = Color.FromArgb(0, 122, 204);

    private readonly NguoiDung _nd;
    private readonly Panel _noiDung = new() { Dock = DockStyle.Fill, BackColor = Color.White };
    private readonly FlowLayoutPanel _menu = new()
    {
        Dock = DockStyle.Fill,
        FlowDirection = FlowDirection.TopDown,
        WrapContents = false,
        AutoScroll = true,
        Padding = new Padding(10, 8, 10, 8),
    };
    private readonly List<Button> _cacNut = new();

    public FormChinh(NguoiDung nd)
    {
        _nd = nd;
        Text = $"QLShop Thời Trang - {nd.HoTen} ({nd.VaiTro})";
        Font = new Font("Segoe UI", 10);
        WindowState = FormWindowState.Maximized;
        MinimumSize = new Size(1024, 680);

        foreach (var (ten, tao) in DanhSachMuc())
        {
            var b = new Button
            {
                Text = ten,
                Width = 212,
                Height = 42,
                FlatStyle = FlatStyle.Flat,
                ForeColor = Color.White,
                BackColor = MauNen,
                TextAlign = ContentAlignment.MiddleLeft,
                Padding = new Padding(12, 0, 0, 0),
                Margin = new Padding(0, 2, 0, 2),
            };
            b.FlatAppearance.BorderSize = 0;
            b.Click += (_, _) => ChonMuc(b, tao);
            _cacNut.Add(b);
            _menu.Controls.Add(b);
        }

        var dangXuat = new Button
        {
            Text = "Đăng xuất",
            Dock = DockStyle.Bottom,
            Height = 42,
            FlatStyle = FlatStyle.Flat,
            ForeColor = Color.White,
            BackColor = Color.FromArgb(120, 40, 40),
        };
        dangXuat.FlatAppearance.BorderSize = 0;
        dangXuat.Click += (_, _) => DialogResult = DialogResult.Retry;

        var chao = new Label
        {
            Text = $"{nd.HoTen}\n{nd.VaiTro}",
            ForeColor = Color.White,
            Dock = DockStyle.Top,
            Height = 62,
            Padding = new Padding(14, 12, 10, 0),
        };

        var trai = new Panel { Dock = DockStyle.Left, Width = 236, BackColor = MauNen };
        trai.Controls.Add(_menu);
        trai.Controls.Add(dangXuat);
        trai.Controls.Add(chao);

        Controls.Add(_noiDung);
        Controls.Add(trai);

        Load += (_, _) => { if (_cacNut.Count > 0) _cacNut[0].PerformClick(); };
    }

    private List<(string Ten, Func<Control> Tao)> DanhSachMuc()
    {
        var ds = new List<(string Ten, Func<Control> Tao)>();
        void Them(string ten, Func<Control> tao) => ds.Add((ten, tao));

        switch (_nd.VaiTro)
        {
            case VaiTro.Admin:
                Them("Nhân viên & tài khoản", () => new UcNhanVien());
                Them("Sản phẩm", () => BangDanhMuc.SanPham());
                Them("Biến thể (size, màu)", () => BangDanhMuc.BienThe());
                Them("Nhà cung cấp", () => BangDanhMuc.NhaCungCap());
                Them("Khuyến mãi", () => BangDanhMuc.KhuyenMai());
                Them("Hạng thành viên", () => BangDanhMuc.HangThanhVien());
                Them("Khách hàng (xem)", () => BangDanhMuc.KhachHang());
                Them("Bán hàng", () => new UcBanHang(_nd));
                Them("Đổi trả", () => new UcDoiTra(_nd));
                Them("Thêm khách hàng", () => new UcThemKhach());
                Them("Tồn kho", () => new UcTonKho());
                Them("Nhập hàng", () => new UcNhapHang(_nd));
                Them("Báo cáo doanh thu", () => new UcBaoCao());
                break;

            case VaiTro.QuanLy:
                Them("Báo cáo doanh thu", () => new UcBaoCao());
                Them("Sản phẩm", () => BangDanhMuc.SanPham());
                Them("Khuyến mãi", () => BangDanhMuc.KhuyenMai());
                Them("Hạng thành viên", () => BangDanhMuc.HangThanhVien());
                break;

            case VaiTro.ThuNgan:
                Them("Bán hàng", () => new UcBanHang(_nd));
                Them("Đổi trả", () => new UcDoiTra(_nd));
                Them("Thêm khách hàng", () => new UcThemKhach());
                Them("Tồn kho", () => new UcTonKho());
                break;

            case VaiTro.ThuKho:
                Them("Nhập hàng", () => new UcNhapHang(_nd));
                Them("Tồn kho", () => new UcTonKho());
                Them("Biến thể (size, màu)", () => BangDanhMuc.BienThe());
                Them("Nhà cung cấp", () => BangDanhMuc.NhaCungCap());
                break;
        }

        return ds;
    }

    private void ChonMuc(Button nut, Func<Control> tao)
    {
        foreach (var b in _cacNut) b.BackColor = MauNen;
        nut.BackColor = MauChon;

        foreach (Control c in _noiDung.Controls) c.Dispose();
        _noiDung.Controls.Clear();

        var uc = tao();
        uc.Dock = DockStyle.Fill;
        _noiDung.Controls.Add(uc);
    }
}
