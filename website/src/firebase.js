import { initializeApp, getApps, getApp } from 'firebase/app';
import { getAuth } from 'firebase/auth';
import { getFirestore } from 'firebase/firestore';

// Authentic Simsdey Firebase configuration from firebase_options.dart
const firebaseConfig = {
  apiKey: "AIzaSyAX_Ep4FOWrqo4G5mD9g_5eQ-kC-FbrDrI",
  appId: "1:613477599198:web:3656a117588cbec863bf4f",
  messagingSenderId: "613477599198",
  projectId: "simsdey",
  authDomain: "simsdey.firebaseapp.com",
  storageBucket: "simsdey.firebasestorage.app",
};

const app = getApps().length > 0 ? getApp() : initializeApp(firebaseConfig);
export const auth = getAuth(app);
export const db = getFirestore(app);
export default app;
