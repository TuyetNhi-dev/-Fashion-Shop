using System.Security.Cryptography;

namespace QLShopWinForms;

/// <summary>
/// Băm và kiểm tra mật khẩu đúng định dạng bảng TaiKhoanNhanVien (file 19):
/// PBKDF2$&lt;số vòng&gt;$&lt;salt base64&gt;$&lt;băm base64&gt;, giống MatKhau.cs của website.
/// </summary>
public static class BamMatKhau
{
    private const int SoVong = 100_000;

    public static string Bam(string matKhau)
    {
        var salt = RandomNumberGenerator.GetBytes(16);
        var bam = Rfc2898DeriveBytes.Pbkdf2(matKhau, salt, SoVong, HashAlgorithmName.SHA256, 32);
        return $"PBKDF2${SoVong}${Convert.ToBase64String(salt)}${Convert.ToBase64String(bam)}";
    }

    public static bool Dung(string matKhau, string chuoiBam)
    {
        var p = chuoiBam.Split('$');
        if (p.Length != 4 || p[0] != "PBKDF2" || !int.TryParse(p[1], out var vong)) return false;
        var mong = Convert.FromBase64String(p[3]);
        var bam = Rfc2898DeriveBytes.Pbkdf2(matKhau, Convert.FromBase64String(p[2]), vong, HashAlgorithmName.SHA256, mong.Length);
        return CryptographicOperations.FixedTimeEquals(bam, mong);
    }

    /// <summary>Quy tắc mật khẩu giống website; trả null nếu đạt, ngược lại trả lý do.</summary>
    public static string? LoiDoManh(string matKhau, string soDienThoai)
    {
        if (matKhau.Length < 8 || matKhau.Length > 64) return "Mật khẩu phải dài từ 8 đến 64 ký tự.";
        if (matKhau.Any(char.IsWhiteSpace)) return "Mật khẩu không được chứa khoảng trắng.";
        if (!matKhau.Any(char.IsLower)) return "Mật khẩu phải có ít nhất một chữ thường.";
        if (!matKhau.Any(char.IsUpper)) return "Mật khẩu phải có ít nhất một chữ hoa.";
        if (!matKhau.Any(char.IsDigit)) return "Mật khẩu phải có ít nhất một chữ số.";
        if (matKhau.All(char.IsLetterOrDigit)) return "Mật khẩu phải có ít nhất một ký tự đặc biệt (ví dụ ! @ # $ %).";
        if (soDienThoai.Length > 0 && matKhau.Contains(soDienThoai)) return "Mật khẩu không được chứa số điện thoại.";
        return null;
    }
}
