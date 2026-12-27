/* =====================================================================
   Website bán hàng gọi REST API /api (Api.cs) thay vì gửi form và tải lại trang:
     - Trang sản phẩm: "Mua ngay" -> POST /api/giohang
     - Giỏ hàng: sửa số lượng / bỏ món -> PUT /api/giohang/{maSP}; đặt hàng -> POST /api/giohang/thanhtoan
   Trình duyệt tắt JavaScript thì các form vẫn gửi như cũ (Razor Pages xử lý).
   ===================================================================== */
'use strict';

const tienVi = v => new Intl.NumberFormat('vi-VN').format(v) + 'đ';

async function goiApi(method, url, body) {
    const r = await fetch('/api' + url, {
        method,
        headers: body ? { 'Content-Type': 'application/json' } : {},
        body: body ? JSON.stringify(body) : undefined
    });
    if (r.status === 401) { location.href = '/Account/Login'; throw new Error('Chưa đăng nhập.'); }
    const data = r.status === 204 ? null : await r.json().catch(() => null);
    if (!r.ok) throw new Error(data?.loi ?? 'Có lỗi xảy ra, vui lòng thử lại.');
    return data;
}

/** Thông báo nổi góc màn hình (dùng lại class thongbao của site.css). */
function bao(msg, loi = false) {
    let t = document.getElementById('bao-noi');
    if (!t) {
        t = document.createElement('p');
        t.id = 'bao-noi';
        t.setAttribute('role', 'status');
        t.style.cssText = 'position:fixed;right:1rem;bottom:1rem;z-index:20;max-width:22rem;margin:0;box-shadow:0 4px 16px rgba(0,0,0,.15)';
        document.body.append(t);
    }
    t.className = 'thongbao ' + (loi ? 'loi' : 'ok');
    t.textContent = msg;
    t.hidden = false;
    clearTimeout(bao.h);
    bao.h = setTimeout(() => t.hidden = true, 3500);
}

/** Số món trên icon giỏ hàng ở đầu trang. */
function capNhatIconGio(soMon) {
    const gio = document.querySelector('.nut-gio');
    if (!gio) return;
    let dem = gio.querySelector('.dem');
    if (!dem && soMon > 0) {
        dem = document.createElement('span');
        dem.className = 'dem';
        dem.setAttribute('aria-hidden', 'true');
        gio.append(dem);
    }
    if (dem) { dem.textContent = soMon; dem.hidden = soMon === 0; }
    gio.setAttribute('aria-label', soMon > 0 ? `Giỏ hàng, ${soMon} món` : 'Giỏ hàng');
}

// ---------- Trang sản phẩm: thêm vào giỏ ----------
document.addEventListener('submit', async e => {
    const f = e.target;
    if (!f.matches('form[action*="handler=Them"]')) return;
    e.preventDefault();
    const maSP = Number(new FormData(f).get('maSPChon'));
    const soLuong = Number(new FormData(f).get('soLuong')) || 1;
    const nut = f.querySelector('button[type="submit"]');
    nut.disabled = true;
    try {
        const kq = await goiApi('POST', '/giohang', { maSP, soLuong });
        const gio = await goiApi('GET', '/giohang');
        capNhatIconGio(gio.soMon);
        bao(`Đã thêm vào giỏ (món này đang có ${kq.soLuong} cái).`);
    } catch (err) {
        bao(err.message, true);
    } finally {
        nut.disabled = false;
    }
});

// ---------- Trang giỏ hàng ----------
async function veLaiGio() {
    const gio = await goiApi('GET', '/giohang');
    if (gio.dong.length === 0) return location.reload();  // hiện trạng thái "giỏ trống" của trang
    const theo = new Map(gio.dong.map(d => [d.maSP, d]));
    for (const li of document.querySelectorAll('.ds-gio li[data-masp]')) {
        const d = theo.get(Number(li.dataset.masp));
        if (!d) { li.remove(); continue; }
        li.classList.toggle('thieu', !d.duHang);
        li.querySelector('.tien').textContent = tienVi(d.thanhTien);
        li.querySelector('input.sl').value = d.soLuong;
        const cb = li.querySelector('.canhbao');
        cb.hidden = d.duHang;
        cb.textContent = d.duHang ? '' : d.dangKinhDoanh ? `Chỉ còn ${d.soLuongTon} cái trong kho` : 'Đã ngừng kinh doanh';
    }
    document.getElementById('tam-tinh').textContent = tienVi(gio.tamTinh);
    document.getElementById('so-mon').textContent = gio.soMon;
    document.getElementById('canh-bao-gio').hidden = gio.duHang;
    capNhatIconGio(gio.soMon);
}

document.addEventListener('submit', async e => {
    const f = e.target;
    if (!f.matches('form[action*="handler=Sua"]')) return;
    e.preventDefault();
    const fd = new FormData(f);
    const maSP = Number(fd.get('maSP'));
    const soLuong = Number(fd.get('soLuong'));
    try {
        await goiApi('PUT', `/giohang/${maSP}`, { soLuong });
        await veLaiGio();
        bao(soLuong === 0 ? 'Đã bỏ món khỏi giỏ.' : 'Đã cập nhật số lượng.');
    } catch (err) {
        bao(err.message, true);
    }
});

document.addEventListener('submit', async e => {
    const f = e.target;
    if (f.id !== 'form-thanh-toan') return;
    e.preventDefault();
    const fd = new FormData(f);
    const loi = document.getElementById('loi-thanh-toan');
    const nut = f.querySelector('button[type="submit"]');
    loi.hidden = true;
    nut.disabled = true;
    try {
        const kq = await goiApi('POST', '/giohang/thanhtoan', {
            phuongThuc: fd.get('phuongThuc'),
            maCode: fd.get('maCode') || null,
            diemSuDung: Number(fd.get('diemSuDung')) || 0
        });
        location.href = `/DonHang?dat=${kq.maHD}`;
    } catch (err) {
        // Lỗi thì CSDL đã ROLLBACK, giỏ giữ nguyên: hiện lỗi tại chỗ, không tải lại trang
        loi.textContent = err.message;
        loi.hidden = false;
        nut.disabled = false;
        veLaiGio().catch(() => { });
    }
});

// ---------- Trang chi tiết sản phẩm: đổi ảnh chính theo màu đang chọn ----------
function doiAnhChinh(nguon) {
    const anh = document.getElementById('anh-chinh');
    if (!anh || !nguon.dataset.anh) return;
    anh.src = nguon.dataset.anh;
    anh.alt = nguon.dataset.alt;
}
document.addEventListener('click', e => {
    const nut = e.target.closest('.nut-anh');
    if (nut) doiAnhChinh(nut);
});
document.addEventListener('change', e => {
    if (!e.target.matches('.ct-form input[name="maSPChon"]')) return;
    doiAnhChinh(e.target);
    const tt = document.getElementById('tinh-trang');
    if (tt) tt.textContent = e.target.dataset.ton;
});
