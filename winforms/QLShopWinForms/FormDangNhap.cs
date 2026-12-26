using System.Drawing;
using System.Windows.Forms;

namespace QLShopWinForms;

public sealed class FormDangNhap : Form
{
    private readonly TextBox _txtTen = new() { Location = new Point(40, 130), Width = 280 };
    private readonly TextBox _txtMk = new() { Location = new Point(40, 190), Width = 280, UseSystemPasswordChar = true };
    private readonly Label _lblLoi = new() { Location = new Point(40, 228), Size = new Size(280, 36), ForeColor = Color.Firebrick };
    private readonly Button _btn = new() { Text = "Đăng nhập", Location = new Point(40, 270), Size = new Size(280, 36) };

    /// <summary>Nhân viên vừa đăng nhập thành công (chỉ có giá trị khi DialogResult = OK).</summary>
    public NguoiDung? NguoiDung { get; private set; }

    public FormDangNhap()
    {
        Text = "QLShop - Đăng nhập nhân viên";
        Font = new Font("Segoe UI", 10);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        MinimizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(360, 330);
        AcceptButton = _btn;

        _btn.Click += DangNhap;

        Controls.AddRange(new Control[]
        {
            new Label { Text = "QLShop Thời Trang", Font = new Font("Segoe UI", 16, FontStyle.Bold), AutoSize = true, Location = new Point(40, 25) },
            new Label { Text = "Đăng nhập tài khoản nhân viên", AutoSize = true, ForeColor = Color.Gray, Location = new Point(42, 65) },
            new Label { Text = "Tên đăng nhập", AutoSize = true, Location = new Point(40, 105) },
            _txtTen,
            new Label { Text = "Mật khẩu", AutoSize = true, Location = new Point(40, 165) },
            _txtMk,
            _lblLoi,
            _btn,
        });
    }

    private void DangNhap(object? sender, EventArgs e)
    {
        var ten = _txtTen.Text.Trim();
        var mk = _txtMk.Text;
        if (ten.Length == 0 || mk.Length == 0)
        {
            _lblLoi.Text = "Nhập đầy đủ tên đăng nhập và mật khẩu.";
            return;
        }

        try
        {
            // Nhân viên đã nghỉ (TrangThai = 0) không đăng nhập được.
            var dt = Db.Bang("""
                SELECT nv.MaNV, nv.HoTen, vt.TenVaiTro, tk.MatKhauHash
                FROM dbo.NhanVien AS nv
                JOIN dbo.VaiTro AS vt ON vt.MaVaiTro = nv.MaVaiTro
                JOIN dbo.TaiKhoanNhanVien AS tk ON tk.MaNV = nv.MaNV
                WHERE nv.TenDangNhap = @u AND nv.TrangThai = 1
                """, Db.P("@u", ten));

            if (dt.Rows.Count != 1 || !BamMatKhau.Dung(mk, (string)dt.Rows[0]["MatKhauHash"]))
            {
                _lblLoi.Text = "Sai tên đăng nhập hoặc mật khẩu, hoặc tài khoản đã ngừng hoạt động.";
                _txtMk.Clear();
                return;
            }

            var r = dt.Rows[0];
            var vt = (string)r["TenVaiTro"];
            if (!VaiTro.CoGiaoDien(vt))
            {
                _lblLoi.Text = $"Vai trò \"{vt}\" chưa có giao diện trên ứng dụng này.";
                return;
            }

            NguoiDung = new NguoiDung((int)r["MaNV"], (string)r["HoTen"], vt);
            DialogResult = DialogResult.OK;
        }
        catch (Exception ex)
        {
            _lblLoi.Text = "Không kết nối được CSDL: " + ex.Message;
        }
    }
}
