import { useState, type FormEvent } from 'react'
import { useNavigate } from 'react-router-dom'
import { api } from '../api'
import { useCart } from '../cart-context'
import { BIAYA_LAYANAN, formatRupiah } from '../format'
import type { MetodeAmbil, MetodePembayaran } from '../types'

const METODE_AMBIL: { value: MetodeAmbil; label: string }[] = [
  { value: 'nomor_meja', label: 'Antar ke meja' },
  { value: 'ambil_sendiri', label: 'Ambil sendiri' },
]

const METODE_PEMBAYARAN: { value: MetodePembayaran; label: string }[] = [
  { value: 'qris', label: 'QRIS' },
  { value: 'ewallet', label: 'E-Wallet' },
  { value: 'kartu', label: 'Kartu' },
  { value: 'tunai', label: 'Tunai (bayar ke kasir)' },
]

export default function PaymentPage() {
  const navigate = useNavigate()
  const { cart, subtotal, clear } = useCart()
  const [metodeAmbil, setMetodeAmbil] = useState<MetodeAmbil>('nomor_meja')
  const [metodePembayaran, setMetodePembayaran] =
    useState<MetodePembayaran>('qris')
  const [submitting, setSubmitting] = useState(false)
  const [error, setError] = useState<string | null>(null)

  if (!cart || cart.items.length === 0) {
    return (
      <main className="page">
        <h1>Pembayaran</h1>
        <p className="muted">Keranjang kosong.</p>
      </main>
    )
  }

  async function handleSubmit(e: FormEvent<HTMLFormElement>) {
    e.preventDefault()
    if (!cart || submitting) return
    setSubmitting(true)
    setError(null)
    try {
      const order = await api.createOrder({
        kode_qr: cart.kodeQr,
        tenant_id: cart.tenantId,
        items: cart.items.map((i) => {
          const catatan = i.catatan.trim()
          return catatan
            ? { menu_id: i.menuId, jumlah: i.jumlah, catatan }
            : { menu_id: i.menuId, jumlah: i.jumlah }
        }),
        metode_ambil: metodeAmbil,
        metode_pembayaran: metodePembayaran,
      })
      const paymentUrl =
        metodePembayaran === 'tunai' ? null : order.pembayaran.payment_link_url
      clear()
      if (paymentUrl) {
        window.location.assign(paymentUrl)
      } else {
        navigate(`/orders/${encodeURIComponent(order.nomor_pesanan)}`)
      }
    } catch {
      setError('Pesanan gagal dibuat. Keranjang Anda masih tersimpan, coba lagi.')
      setSubmitting(false)
    }
  }

  return (
    <main className="page">
      <h1>Pembayaran</h1>
      <form onSubmit={handleSubmit}>
        <fieldset>
          <legend>Cara mengambil</legend>
          {METODE_AMBIL.map((o) => (
            <label key={o.value} className="option">
              <input
                type="radio"
                name="metode_ambil"
                value={o.value}
                checked={metodeAmbil === o.value}
                onChange={() => setMetodeAmbil(o.value)}
              />
              {o.label}
            </label>
          ))}
        </fieldset>

        <fieldset>
          <legend>Metode pembayaran</legend>
          {METODE_PEMBAYARAN.map((o) => (
            <label key={o.value} className="option">
              <input
                type="radio"
                name="metode_pembayaran"
                value={o.value}
                checked={metodePembayaran === o.value}
                onChange={() => setMetodePembayaran(o.value)}
              />
              {o.label}
            </label>
          ))}
        </fieldset>

        <p className="total-line">
          <span>Total</span>
          <strong>{formatRupiah(subtotal + BIAYA_LAYANAN)}</strong>
        </p>

        {error && (
          <p role="alert" className="error">
            {error}
          </p>
        )}

        <button type="submit" className="block" disabled={submitting}>
          {submitting ? 'Memproses…' : 'Bayar sekarang'}
        </button>
      </form>
    </main>
  )
}
