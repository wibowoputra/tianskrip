import { Navigate, Route, Routes } from 'react-router-dom'
import CartPage from './pages/CartPage'
import MenuPage from './pages/MenuPage'
import OrderPage from './pages/OrderPage'
import PaymentPage from './pages/PaymentPage'
import ScanPage from './pages/ScanPage'
import './App.css'

function App() {
  return (
    <Routes>
      <Route path="/" element={<Navigate to="/q/demo" replace />} />
      <Route path="/q/:kode" element={<ScanPage />} />
      <Route path="/q/:kode/tenant/:tenantId" element={<MenuPage />} />
      <Route path="/keranjang" element={<CartPage />} />
      <Route path="/pembayaran" element={<PaymentPage />} />
      <Route path="/orders/:nomor" element={<OrderPage />} />
    </Routes>
  )
}

export default App
