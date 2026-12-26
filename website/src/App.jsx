import React, { useEffect } from 'react';
import { Routes, Route, Navigate, useLocation } from 'react-router-dom';
import Navbar from './components/Navbar';
import Footer from './components/Footer';
import FloatingCurrencySwitcher from './components/FloatingCurrencySwitcher';
import PageSEO from './components/PageSEO';
import CookieConsentBanner, { hasOptionalStorageConsent } from './components/CookieConsentBanner';
import { initAnalyticsConsentListener, trackPageView } from './services/analyticsService';
import MobileAppShell from './components/mobile/MobileAppShell';
import MobileProfileScreen from './components/mobile/MobileProfileScreen';
import useIsMobileViewport from './hooks/useIsMobileViewport';

// Customer Pages
import HomePage from './pages/HomePage';
import EsimMarketplacePage from './pages/EsimMarketplacePage';
import VerifyPage from './pages/VerifyPage';
import NumbersMarketplacePage from './pages/NumbersMarketplacePage';
import WalletPage from './pages/WalletPage';
import CompatibilityPage from './pages/CompatibilityPage';
import ReferralsPage from './pages/ReferralsPage';
import LegalPage from './pages/LegalPage';

// Admin Pages
import AdminLayout from './pages/admin/AdminLayout';
import AdminDashboardPage from './pages/admin/AdminDashboardPage';
import AdminProvidersPage from './pages/admin/AdminProvidersPage';
import AdminPricingPage from './pages/admin/AdminPricingPage';
import AdminUsersPage from './pages/admin/AdminUsersPage';
import AdminBroadcastPage from './pages/admin/AdminBroadcastPage';
import AdminOrdersPage from './pages/admin/AdminOrdersPage';
import AdminSupportPage from './pages/admin/AdminSupportPage';
import AdminAuditPage from './pages/admin/AdminAuditPage';
import AdminWelcomeEmailPage from './pages/admin/AdminWelcomeEmailPage';

function CustomerLayout({ children }) {
  const isMobile = useIsMobileViewport();

  if (isMobile) {
    return (
      <>
        <PageSEO />
        <MobileAppShell>{children}</MobileAppShell>
        <CookieConsentBanner />
      </>
    );
  }

  return (
    <div className="min-h-screen flex flex-col bg-[#090D16]">
      <a
        href="#main-content"
        className="sr-only focus:not-sr-only focus:fixed focus:top-4 focus:left-4 focus:z-[60] focus:px-4 focus:py-2.5 focus:rounded-xl focus:bg-brand-500 focus:text-obsidian-bg focus:font-extrabold focus:text-xs focus:shadow-2xl"
      >
        Skip to main content
      </a>
      <PageSEO />
      <Navbar />
      <main id="main-content" tabIndex={-1} className="flex-1 focus:outline-none">
        {children}
      </main>
      <Footer />
      <FloatingCurrencySwitcher />
      <CookieConsentBanner />
    </div>
  );
}

export default function App() {
  const location = useLocation();

  useEffect(() => {
    initAnalyticsConsentListener();
  }, []);

  useEffect(() => {
    const pagePath = `${location.pathname}${location.search}`;
    const timer = setTimeout(() => {
      trackPageView(pagePath, document.title);
    }, 0);
    return () => clearTimeout(timer);
  }, [location.pathname, location.search]);

  // Capture ?ref=REFERRAL_CODE anywhere (excluding Paystack wallet callbacks ?ref=pstk_...)
  useEffect(() => {
    const params = new URLSearchParams(location.search);
    const refParam = params.get('ref')?.trim();
    if (
      refParam &&
      !location.pathname.startsWith('/wallet') &&
      !refParam.toLowerCase().startsWith('pstk_')
    ) {
      try {
        const upperCode = refParam.toUpperCase();
        sessionStorage.setItem('simsdey_pending_ref', upperCode);
        if (hasOptionalStorageConsent()) {
          localStorage.setItem('simsdey_pending_ref', upperCode);
        }
      } catch (_) {}
    }
  }, [location.search, location.pathname]);

  return (
    <Routes>
      {/* Customer Routes */}
      <Route path="/" element={<CustomerLayout><HomePage /></CustomerLayout>} />
      <Route path="/home" element={<Navigate to="/" replace />} />
      <Route path="/esim" element={<CustomerLayout><EsimMarketplacePage /></CustomerLayout>} />
      <Route path="/verify" element={<CustomerLayout><VerifyPage /></CustomerLayout>} />
      <Route path="/sms-verification" element={<CustomerLayout><VerifyPage /></CustomerLayout>} />
      <Route path="/numbers" element={<CustomerLayout><NumbersMarketplacePage /></CustomerLayout>} />
      <Route path="/wallet" element={<CustomerLayout><WalletPage /></CustomerLayout>} />
      <Route path="/profile" element={<CustomerLayout><MobileProfileScreen /></CustomerLayout>} />
      <Route path="/compatibility" element={<CustomerLayout><CompatibilityPage /></CustomerLayout>} />
      <Route path="/referrals" element={<CustomerLayout><ReferralsPage /></CustomerLayout>} />
      <Route path="/privacy" element={<CustomerLayout><LegalPage type="privacy" /></CustomerLayout>} />
      <Route path="/terms" element={<CustomerLayout><LegalPage type="terms" /></CustomerLayout>} />
      <Route path="/cookies" element={<CustomerLayout><LegalPage type="cookies" /></CustomerLayout>} />
      <Route path="/refund-policy" element={<CustomerLayout><LegalPage type="refund" /></CustomerLayout>} />

      {/* Admin Portal Routes */}
      <Route path="/admin" element={<AdminLayout />}>
        <Route index element={<AdminDashboardPage />} />
        <Route path="providers" element={<AdminProvidersPage />} />
        <Route path="pricing" element={<AdminPricingPage />} />
        <Route path="users" element={<AdminUsersPage />} />
        <Route path="broadcast" element={<AdminBroadcastPage />} />
        <Route path="welcome-email" element={<AdminWelcomeEmailPage />} />
        <Route path="orders" element={<AdminOrdersPage />} />
        <Route path="support" element={<AdminSupportPage />} />
        <Route path="audit" element={<AdminAuditPage />} />
      </Route>

      {/* Fallback */}
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
}
