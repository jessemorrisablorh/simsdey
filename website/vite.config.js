import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig({
  plugins: [react()],
  server: {
    port: 3000,
    open: true,
    proxy: {
      '/api/esimaccess': {
        target: 'https://api.esimaccess.com/api/v1',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/esimaccess/, ''),
      },
      '/api/smspool': {
        target: 'https://api.smspool.net',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/smspool/, ''),
      },
      '/api/5sim': {
        target: 'https://5sim.net/v1',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/5sim/, ''),
      },
      '/api/telnyx': {
        target: 'https://api.telnyx.com/v2',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/telnyx/, ''),
      },
      '/api/paystack': {
        target: 'https://api.paystack.co',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/paystack/, ''),
      },
      '/api/smsactivate': {
        target: 'https://api.sms-activate.org',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/smsactivate/, ''),
      },
    },
  },
  build: {
    rollupOptions: {
      output: {
        manualChunks: {
          vendor: ['react', 'react-dom', 'react-router-dom'],
          firebase: ['firebase/app', 'firebase/auth', 'firebase/firestore'],
          icons: ['lucide-react'],
        },
      },
    },
    chunkSizeWarningLimit: 800,
  },
});
