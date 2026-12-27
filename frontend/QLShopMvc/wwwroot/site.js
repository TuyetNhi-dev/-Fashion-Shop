/* =====================================================================
   Website bán hàng gọi REST API /api (Api.cs) thay vì gửi form và tải lại trang:
     - Trang sản phẩm: "Thêm vào giỏ" / "Mua ngay" -> POST /api/giohang (Mua ngay thêm xong sang trang giỏ)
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
    const muaNgay = e.submitter?.name === 'muaNgay';   // "Mua ngay": thêm xong sang trang giỏ để đặt hàng
    const nut = f.querySelectorAll('button[type="submit"]');
    nut.forEach(n => n.disabled = true);
    try {
        const kq = await goiApi('POST', '/giohang', { maSP, soLuong });
        if (muaNgay) return void (location.href = '/GioHang');
        const gio = await goiApi('GET', '/giohang');
        capNhatIconGio(gio.soMon);
        bao(`Đã thêm vào giỏ (món này đang có ${kq.soLuong} cái).`);
    } catch (err) {
        bao(err.message, true);
    } finally {
        nut.forEach(n => n.disabled = false);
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
    const tienGoc = gio.dong.reduce((t, d) => t + d.giaGoc * d.soLuong, 0);
    document.getElementById('tien-goc').textContent = tienVi(tienGoc);
    document.getElementById('tien-giam').textContent = '−' + tienVi(tienGoc - gio.tamTinh);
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
    anh.onerror = () => { anh.onerror = null; anh.src = '/images/khong-co-anh.svg'; };   // màu này chưa có file ảnh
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

// ---------- Hiệu ứng giao diện (dùng chung cho trang bán hàng và trang quản trị) ----------

/** Chọn màu bằng chấm tròn: dựng từ các dòng màu có sẵn (.dong-mau), mỗi lúc chỉ hiện size của màu đang chọn.
    Radio maSPChon giữ nguyên, nên phần gửi form không đổi. */
for (const bo of document.querySelectorAll('.bienthe')) {
    const hang = [...bo.querySelectorAll('.dong-mau')];
    const ds = document.createElement('div');
    ds.className = 'ds-cham';
    ds.setAttribute('role', 'group');
    ds.setAttribute('aria-label', 'Chọn màu');
    const hien = h => hang.forEach((x, i) => {
        x.hidden = x !== h;
        ds.children[i].setAttribute('aria-pressed', x === h);
    });
    for (const h of hang) {
        const con = [...h.querySelectorAll('input:enabled')];   // size còn hàng của màu này
        const cham = document.createElement('button');
        cham.type = 'button';
        cham.className = 'cham';
        cham.dataset.mau = h.dataset.mau;
        cham.title = h.dataset.mau + (con.length ? '' : ' (hết hàng)');
        cham.setAttribute('aria-label', 'Màu ' + cham.title);
        cham.disabled = con.length === 0;
        cham.addEventListener('click', () => {
            const size = bo.querySelector('input:checked')?.dataset.size;
            const chon = con.find(r => r.dataset.size === size) ?? con[0];
            chon.checked = true;
            hien(h);
            chon.dispatchEvent(new Event('change', { bubbles: true }));   // đổi ảnh chính, tình trạng hàng
        });
        ds.append(cham);
    }
    hang[0].before(ds);
    hien(hang.find(h => h.querySelector('input:checked')) ?? hang[0]);
}

/** Băng ảnh trang chủ: nút trước/sau và chấm vị trí. Không có JavaScript thì vẫn vuốt/cuộn ngang được. */
for (const bang of document.querySelectorAll('.bang')) {
    const truot = bang.querySelector('.bang-truot');
    const cham = bang.querySelector('.bang-cham').children;
    const so = truot.children.length;
    const viTri = () => Math.round(truot.scrollLeft / truot.clientWidth);
    const nut = (lop, buoc) => {
        const n = bang.querySelector(lop);
        n.hidden = false;
        n.addEventListener('click', () => truot.scrollTo({ left: (viTri() + buoc + so) % so * truot.clientWidth }));
    };
    nut('.truoc', -1);
    nut('.sau', 1);
    truot.addEventListener('scroll', () => [...cham].forEach((c, i) => c.classList.toggle('dang', i === viTri())), { passive: true });
}

/** Nút mở/đóng menu trên màn hình hẹp: <button data-mo="id của menu">. Bấm ra ngoài hoặc Esc thì đóng. */
function dongMo(nut, mo) {
    document.getElementById(nut.dataset.mo).classList.toggle('mo', mo);
    nut.setAttribute('aria-expanded', mo);
}
document.addEventListener('click', e => {
    for (const nut of document.querySelectorAll('[data-mo]')) {
        if (nut.contains(e.target)) dongMo(nut, nut.getAttribute('aria-expanded') !== 'true');
        else if (!document.getElementById(nut.dataset.mo).contains(e.target)) dongMo(nut, false);
    }
    const tk = document.querySelector('.tk[open]');
    if (tk && !tk.contains(e.target)) tk.open = false;
});
document.addEventListener('keydown', e => {
    if (e.key !== 'Escape') return;
    const nut = document.querySelector('[data-mo][aria-expanded="true"]');
    if (nut) { dongMo(nut, false); nut.focus(); }
    const tk = document.querySelector('.tk[open]');
    if (tk) { tk.open = false; tk.querySelector('summary').focus(); }
});

/** Form có data-khoa-gui: khóa nút trong lúc gửi để không gửi 2 lần. */
document.addEventListener('submit', e => {
    if (e.defaultPrevented || !e.target.matches('[data-khoa-gui]')) return;
    const nut = e.target.querySelector('button:not([type="button"])');
    nut.dataset.chu = nut.textContent;
    nut.textContent = 'Đang xử lý…';
    nut.setAttribute('aria-busy', 'true');
    nut.disabled = true;
});
window.addEventListener('pageshow', () => {   // bấm Back quay lại trang: mở khóa nút
    for (const nut of document.querySelectorAll('button[aria-busy]')) {
        nut.textContent = nut.dataset.chu;
        nut.removeAttribute('aria-busy');
        nut.disabled = false;
    }
});

/** Ô nhập sai (theo required, min, pattern... của HTML): hiện lỗi tiếng Việt ngay dưới ô thay cho bong bóng của trình duyệt. */
function loiONhap(o) {
    const v = o.validity;
    if (v.valueMissing) return o.type === 'file' ? 'Vui lòng chọn file.' : 'Vui lòng nhập ô này.';
    if (v.badInput) return 'Giá trị nhập không hợp lệ.';
    if (v.typeMismatch) return o.type === 'email' ? 'Email không đúng dạng (ví dụ: ten@email.com).' : 'Giá trị không đúng dạng.';
    if (v.patternMismatch) return o.title || 'Giá trị không đúng dạng.';
    if (v.tooShort) return `Tối thiểu ${o.minLength} ký tự.`;
    if (v.rangeUnderflow) return `Giá trị nhỏ nhất là ${o.min}.`;
    if (v.rangeOverflow) return `Giá trị lớn nhất là ${o.max}.`;
    return o.validationMessage;
}
function xoaLoiO(o) {
    if (!o.hasAttribute('aria-invalid')) return;
    o.removeAttribute('aria-invalid');
    const cu = o.nextElementSibling;
    if (cu?.classList.contains('loi-o')) cu.remove();
}
document.addEventListener('invalid', e => {
    const o = e.target;
    if (o.type === 'radio') return;
    e.preventDefault();
    xoaLoiO(o);
    if (o === o.form.querySelector(':is(input, select, textarea):invalid')) o.focus();   // ô sai đầu tiên
    o.setAttribute('aria-invalid', 'true');
    const loi = document.createElement('small');
    loi.className = 'loi-o';
    loi.setAttribute('role', 'alert');
    loi.textContent = loiONhap(o);
    o.after(loi);
}, true);
document.addEventListener('input', e => xoaLoiO(e.target));
