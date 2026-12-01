// Import the functions you need from the SDKs you need
import { initializeApp } from "firebase/app";
import { getAnalytics } from "firebase/analytics";
import { getAuth } from "firebase/auth";
import { getFirestore } from "firebase/firestore";

// Your web app's Firebase configuration
// For Firebase JS SDK v7.20.0 and later, measurementId is optional
const firebaseConfig = {
    apiKey: "AIzaSyDJ7d4EtyO4d47YmL04E8S1dZOR9hfKlCM",
    authDomain: "my-bank-app-600ec.firebaseapp.com",
    projectId: "my-bank-app-600ec",
    storageBucket: "my-bank-app-600ec.firebasestorage.app",
    messagingSenderId: "191068010547",
    appId: "1:191068010547:web:a18d96b18c2128387b4b46",
    measurementId: "G-XW9FEF9FFV"
};

// Initialize Firebase
const app = initializeApp(firebaseConfig);
getAnalytics(app);

export const auth = getAuth(app);
export const db = getFirestore(app);
export default app;