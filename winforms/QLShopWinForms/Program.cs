namespace QLShopWinForms;

static class Program
{
    [STAThread]
    static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);

        // Vòng đăng nhập: đăng xuất (DialogResult.Retry) thì quay lại form đăng nhập.
        while (true)
        {
            NguoiDung nd;
            using (var dn = new FormDangNhap())
            {
                if (dn.ShowDialog() != DialogResult.OK || dn.NguoiDung is null) return;
                nd = dn.NguoiDung;
            }

            using var chinh = new FormChinh(nd);
            if (chinh.ShowDialog() != DialogResult.Retry) return;
        }
    }
}
