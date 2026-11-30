import { Link } from 'react-router-dom'
import { useCart } from '../cart-context'
import { BIAYA_LAYANAN, formatRupiah } from '../format'

export default function CartPage() {
  const { cart, subtotal, setJumlah, setCatatan, clear } = useCart()

  if (!cart || cart.items.length === 0) {
    return (
      <main className="page">
        <h1>Keranjang</h1>
        <p className="muted">Keranjang kosong.</p>
      </main>
    )
  }

  return (
    <main className="page">
      <Link className="back" to={`/q/${encodeURIComponent(cart.kodeQr)}`}>
        ← Kembali
      </Link>
      <h1>Keranjang</h1>
      <p className="muted">{cart.tenantName}</p>

      <ul className="list">
        {cart.items.map((item) => (
          <li key={item.menuId} className="cart-item">
            <div className="row">
              <strong>{item.namaMenu}</strong>
              <span>{formatRupiah(item.harga * item.jumlah)}</span>
            </div>
            <div className="row">
              <div className="qty">
                <button
                  type="button"
                  aria-label={`Kurangi ${item.namaMenu}`}
                  onClick={() => setJumlah(item.menuId, item.jumlah - 1)}
                >
                  −
                </button>
                <span aria-label={`Jumlah ${item.namaMenu}`}>{item.jumlah}</span>
                <button
                  type="button"
                  aria-label={`Tambah ${item.namaMenu}`}
                  onClick={() => setJumlah(item.menuId, item.jumlah + 1)}
                >
                  +
                </button>
              </div>
              <button
                type="button"
                className="link"
                onClick={() => setJumlah(item.menuId, 0)}
              >
                Hapus
              </button>
            </div>
            <label className="field">
              Catatan
              <input
                type="text"
                maxLength={255}
                value={item.catatan}
                placeholder="mis. tanpa sendok"
                onChange={(e) => setCatatan(item.menuId, e.target.value)}
              />
            </label>
          </li>
        ))}
      </ul>

      <dl className="summary">
        <div>
          <dt>Subtotal</dt>
          <dd>{formatRupiah(subtotal)}</dd>
        </div>
        <div>
          <dt>Biaya layanan</dt>
          <dd>{formatRupiah(BIAYA_LAYANAN)}</dd>
        </div>
        <div className="total">
          <dt>Total</dt>
          <dd>{formatRupiah(subtotal + BIAYA_LAYANAN)}</dd>
        </div>
      </dl>

      <Link className="button block" to="/pembayaran">
        Lanjut ke pembayaran
      </Link>
      <button type="button" className="link" onClick={clear}>
        Kosongkan keranjang
      </button>
    </main>
  )
}
