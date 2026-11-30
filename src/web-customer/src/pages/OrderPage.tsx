import { useEffect, useState } from 'react'
import { useParams, useSearchParams } from 'react-router-dom'
import { api } from '../api'
import { formatRupiah } from '../format'
import type { OrderResponse } from '../types'

const STATUS_LABEL: Record<string, string> = {
  menunggu_pembayaran: 'Menunggu pembayaran',
  dibayar: 'Pembayaran diterima',
  diterima: 'Pesanan diterima penjual',
  disiapkan: 'Sedang disiapkan',
  siap: 'Siap diambil',
  selesai: 'Selesai',
  dibatalkan: 'Dibatalkan',
}

const ESTIMATE_STATUSES = ['dibayar', 'diterima', 'disiapkan']

type LoadState =
  | { status: 'loading' }
  | { status: 'error' }
  | { status: 'ready'; order: OrderResponse }

export default function OrderPage() {
  const { nomor = '' } = useParams()
  const [searchParams] = useSearchParams()
  const [state, setState] = useState<LoadState>({ status: 'loading' })

  useEffect(() => {
    let active = true
    api
      .getOrder(nomor)
      .then((order) => {
        if (active) setState({ status: 'ready', order })
      })
      .catch(() => {
        if (active) setState({ status: 'error' })
      })
    return () => {
      active = false
    }
  }, [nomor])

  if (state.status === 'loading') {
    return (
      <main className="page">
        <p role="status">Memuat pesanan…</p>
      </main>
    )
  }

  if (state.status === 'error') {
    return (
      <main className="page">
        <h1>Pesanan tidak ditemukan</h1>
      </main>
    )
  }

  const { order } = state
  const cancelled = searchParams.get('status') === 'cancel'

  return (
    <main className="page">
      <h1>Pesanan {order.nomor_pesanan}</h1>

      {cancelled && (
        <p role="alert" className="error">
          Pembayaran dibatalkan. Pesanan Anda masih menunggu pembayaran.
        </p>
      )}

      <div className="card static">
        <p>
          Status: <strong>{STATUS_LABEL[order.status_pesanan] ?? order.status_pesanan}</strong>
        </p>
        <p>
          Total: <strong>{formatRupiah(order.total_harga)}</strong>
        </p>
        {ESTIMATE_STATUSES.includes(order.status_pesanan) && (
          <p className="muted">Perkiraan siap 15–20 menit.</p>
        )}
      </div>
    </main>
  )
}
