import { initializeApp, getApps, getApp } from 'firebase/app';
import { getAuth } from 'firebase/auth';
import { getFirestore } from 'firebase/firestore';

const measurementId = (import.meta.env.VITE_FIREBASE_MEASUREMENT_ID || 'G-5G44S416HZ').trim();

// Authentic Simsdey Firebase configuration from firebase_options.dart
const firebaseConfig = {
  apiKey: "AIzaSyAX_Ep4FOWrqo4G5mD9g_5eQ-kC-FbrDrI",
  appId: "1:613477599198:web:3656a117588cbec863bf4f",
  messagingSenderId: "613477599198",
  projectId: "simsdey",
  authDomain: "simsdey.firebaseapp.com",
  storageBucket: "simsdey.firebasestorage.app",
  ...(measurementId ? { measurementId } : {}),
};

const app = getApps().length > 0 ? getApp() : initializeApp(firebaseConfig);
export const firebaseMeasurementId = measurementId;
export const auth = getAuth(app);
export const db = getFirestore(app);
export default app;
