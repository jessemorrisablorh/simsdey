import React from 'react';
import { Routes, Route, Navigate } from 'react-router-dom';
import Navbar from './components/Navbar';
import Footer from './components/Footer';
import FloatingCurrencySwitcher from './components/FloatingCurrencySwitcher';
import PageSEO from './components/PageSEO';

// Customer Pages
import HomePage from './pages/HomePage';
import EsimMarketplacePage from './pages/EsimMarketplacePage';
import VerifyPage from './pages/VerifyPage';
import NumbersMarketplacePage from './pages/NumbersMarketplacePage';
import WalletPage from './pages/WalletPage';
import CompatibilityPage from './pages/CompatibilityPage';
import ReferralsPage from './pages/ReferralsPage';

// Admin Pages
import AdminLayout from './pages/admin/AdminLayout';
import AdminDashboardPage from './pages/admin/AdminDashboardPage';
import AdminProvidersPage from './pages/admin/AdminProvidersPage';
import AdminPricingPage from './pages/admin/AdminPricingPage';
import AdminUsersPage from './pages/admin/AdminUsersPage';
import AdminBroadcastPage from './pages/admin/AdminBroadcastPage';
import AdminOrdersPage from './pages/admin/AdminOrdersPage';
import AdminSupportPage from './pages/admin/AdminSupportPage';

function CustomerLayout({ children }) {
  return (
    <div className="min-h-screen flex flex-col bg-[#090D16]">
      <PageSEO />
      <Navbar />
      <main className="flex-1">{children}</main>
      <Footer />
      <FloatingCurrencySwitcher />
    </div>
  );
}

export default function App() {
  return (
    <Routes>
      {/* Customer Routes */}
      <Route path="/" element={<CustomerLayout><HomePage /></CustomerLayout>} />
      <Route path="/esim" element={<CustomerLayout><EsimMarketplacePage /></CustomerLayout>} />
      <Route path="/verify" element={<CustomerLayout><VerifyPage /></CustomerLayout>} />
      <Route path="/sms-verification" element={<CustomerLayout><VerifyPage /></CustomerLayout>} />
      <Route path="/numbers" element={<CustomerLayout><NumbersMarketplacePage /></CustomerLayout>} />
      <Route path="/wallet" element={<CustomerLayout><WalletPage /></CustomerLayout>} />
      <Route path="/compatibility" element={<CustomerLayout><CompatibilityPage /></CustomerLayout>} />
      <Route path="/referrals" element={<CustomerLayout><ReferralsPage /></CustomerLayout>} />

      {/* Admin Portal Routes */}
      <Route path="/admin" element={<AdminLayout />}>
        <Route index element={<AdminDashboardPage />} />
        <Route path="providers" element={<AdminProvidersPage />} />
        <Route path="pricing" element={<AdminPricingPage />} />
        <Route path="users" element={<AdminUsersPage />} />
        <Route path="broadcast" element={<AdminBroadcastPage />} />
        <Route path="orders" element={<AdminOrdersPage />} />
        <Route path="support" element={<AdminSupportPage />} />
      </Route>

      {/* Fallback */}
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
}
