import { useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { api } from '../api'
import type { QrResolveResponse, TenantNavState } from '../types'

type LoadState =
  | { status: 'loading' }
  | { status: 'error' }
  | { status: 'ready'; data: QrResolveResponse }

export default function ScanPage() {
  const { kode = '' } = useParams()
  const [state, setState] = useState<LoadState>({ status: 'loading' })

  useEffect(() => {
    let active = true
    api
      .resolveQr(kode)
      .then((data) => {
        if (active) setState({ status: 'ready', data })
      })
      .catch(() => {
        if (active) setState({ status: 'error' })
      })
    return () => {
      active = false
    }
  }, [kode])

  if (state.status === 'loading') {
    return (
      <main className="page">
        <p role="status">Memuat…</p>
      </main>
    )
  }

  if (state.status === 'error') {
    return (
      <main className="page">
        <h1>QR tidak dikenali</h1>
        <p className="muted">Pastikan Anda memindai QR yang ada di meja.</p>
      </main>
    )
  }

  const { lokasi, meja, tenants } = state.data

  return (
    <main className="page">
      <h1>{lokasi.nama_lokasi}</h1>
      <p className="muted">Meja {meja.nomor_meja}</p>
      <h2>Pilih tenant</h2>
      <ul className="list">
        {tenants.map((t) => {
          if (t.status !== 'aktif') {
            return (
              <li key={t.id}>
                <span className="card disabled" aria-disabled="true">
                  {t.nama_tenant} <small>(tutup)</small>
                </span>
              </li>
            )
          }
          const navState: TenantNavState = {
            tenantName: t.nama_tenant,
            nomorMeja: meja.nomor_meja,
            namaLokasi: lokasi.nama_lokasi,
          }
          return (
            <li key={t.id}>
              <Link
                className="card"
                to={`/q/${encodeURIComponent(kode)}/tenant/${t.id}`}
                state={navState}
              >
                {t.nama_tenant}
              </Link>
            </li>
          )
        })}
      </ul>
    </main>
  )
}
