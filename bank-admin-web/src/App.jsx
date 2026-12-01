import { useEffect, useMemo, useState } from "react";
import { onAuthStateChanged, signInWithEmailAndPassword, signOut } from "firebase/auth";
import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDoc,
  increment,
  limit,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  updateDoc,
} from "firebase/firestore";
import {
  Activity,
  ArrowDownLeft,
  ArrowUpRight,
  Award,
  BellRing,
  Building2,
  DollarSign,
  Download,
  Eye,
  KeyRound,
  Lock,
  LogOut,
  PieChart,
  PlusCircle,
  Search,
  Send,
  ShieldCheck,
  Smartphone,
  Snowflake,
  Trash2,
  TrendingUp,
  Unlock,
  UserCheck,
  Users,
  Wallet,
  X,
} from "lucide-react";
import * as XLSX from "xlsx";
import { auth, db } from "./firebase";

const EMAIL_DOMAIN = "mybank.com";

const TX_TYPE_META = {
  transfer: { label: "ផ្ទេរប្រាក់ (Transfer)", color: "#0284c7" },
  deposit: { label: "ដាក់ប្រាក់ (Deposit)", color: "#16a34a" },
  withdraw: { label: "ដកប្រាក់ (Withdraw)", color: "#dc2626" },
  exchange: { label: "ប្តូរប្រាក់ (FX Exchange)", color: "#7c3aed" },
  bill: { label: "ទូទាត់វិក្កយបត្រ (Bill)", color: "#ea580c" },
  topup: { label: "បញ្ចូលកាតទូរសព្ទ (Top-Up)", color: "#0d9488" },
  cashback: { label: "ប្រាក់ត្រឡប់វិញ (Cashback)", color: "#db2777" },
  fixed_deposit_open: { label: "បើកប្រាក់បញ្ញើមានកាលកំណត់", color: "#ca8a04" },
  fixed_deposit: { label: "ប្រាក់បញ្ញើមានកាលកំណត់", color: "#ca8a04" },
  card_payment: { label: "ទូទាត់តាមកាត (Card Payment)", color: "#4f46e5" },
};

function formatKhr(amount) {
  return `${Math.round(Number(amount || 0)).toLocaleString("en-US")} ៛`;
}

function formatDate(ts) {
  if (!ts || !ts.toDate) return "-";
  const d = ts.toDate();
  return d.toLocaleString("en-GB", {
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

function downloadExcel(filename, sheetName, headers, rows, colWidths = []) {
  const worksheetData = [headers, ...rows];
  const worksheet = XLSX.utils.aoa_to_sheet(worksheetData);

  if (colWidths.length > 0) {
    worksheet["!cols"] = colWidths.map((wch) => ({ wch }));
  }

  const workbook = XLSX.utils.book_new();
  XLSX.utils.book_append_sheet(workbook, worksheet, sheetName);
  XLSX.writeFile(workbook, filename);
}

export default function App() {
  const [user, setUser] = useState(null);
  const [adminProfile, setAdminProfile] = useState(null);
  const [authLoading, setAuthLoading] = useState(true);

  // Login form state
  const [phoneInput, setPhoneInput] = useState("");
  const [passwordInput, setPasswordInput] = useState("");
  const [loginError, setLoginError] = useState("");
  const [isLoggingIn, setIsLoggingIn] = useState(false);

  // Active Page/Tab: analytics | transactions | users | announcements
  const [activeTab, setActiveTab] = useState("analytics");
  const [usersList, setUsersList] = useState([]);
  const [transactions, setTransactions] = useState([]);
  const [announcements, setAnnouncements] = useState([]);

  // Filters & Search
  const [userSearch, setUserSearch] = useState("");
  const [txCurrencyFilter, setTxCurrencyFilter] = useState("ALL");
  const [txSearch, setTxSearch] = useState("");

  // Quick Deposit Modal state
  const [depositTarget, setDepositTarget] = useState(null);
  const [depositCurrency, setDepositCurrency] = useState("USD");
  const [depositAmount, setDepositAmount] = useState("");
  const [isDepositing, setIsDepositing] = useState(false);

  // Customer Detail Modal state
  const [selectedUserId, setSelectedUserId] = useState(null);
  const [selectedUserLogins, setSelectedUserLogins] = useState([]);
  const [loadingLogins, setLoadingLogins] = useState(false);
  const [withdrawCurrency, setWithdrawCurrency] = useState("USD");
  const [withdrawAmount, setWithdrawAmount] = useState("");
  const [withdrawNote, setWithdrawNote] = useState("");
  const [isWithdrawing, setIsWithdrawing] = useState(false);

  // Announcement form state
  const [tag, setTag] = useState("សេចក្តីប្រកាស");
  const [titleKm, setTitleKm] = useState("");
  const [titleEn, setTitleEn] = useState("");
  const [bodyKm, setBodyKm] = useState("");
  const [bodyEn, setBodyEn] = useState("");
  const [isPublishing, setIsPublishing] = useState(false);
  const [statusBanner, setStatusBanner] = useState("");

  // Admin Role Gate
  useEffect(() => {
    const unsub = onAuthStateChanged(auth, async (currentUser) => {
      if (!currentUser) {
        setUser(null);
        setAdminProfile(null);
        setAuthLoading(false);
        return;
      }

      try {
        const snap = await getDoc(doc(db, "users", currentUser.uid));
        const profile = snap.exists() ? snap.data() : null;
        if (!profile || profile.role !== "admin") {
          await signOut(auth);
          setUser(null);
          setAdminProfile(null);
          setLoginError(
            "គណនីរបស់អ្នកមិនមានសិទ្ធិជា Admin ទេ! សូមកំណត់ role = 'admin' ក្នុង Firestore ជាមុនសិន។"
          );
        } else {
          setUser(currentUser);
          setAdminProfile({ id: currentUser.uid, ...profile });
          setLoginError("");
        }
      } catch {
        await signOut(auth);
        setUser(null);
        setAdminProfile(null);
        setLoginError("មិនអាចផ្ទៀងផ្ទាត់សិទ្ធិ Admin បានទេ។");
      } finally {
        setAuthLoading(false);
      }
    });
    return () => unsub();
  }, []);

  // Load real-time collections when authenticated as admin
  useEffect(() => {
    if (!user) return;

    const unsubUsers = onSnapshot(collection(db, "users"), (snap) => {
      const items = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setUsersList(items);
    });

    const txQuery = query(
      collection(db, "transactions"),
      orderBy("timestamp", "desc"),
      limit(200)
    );
    const unsubTx = onSnapshot(txQuery, (snap) => {
      const items = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setTransactions(items);
    });

    const annQuery = query(
      collection(db, "announcements"),
      orderBy("createdAt", "desc"),
      limit(30)
    );
    const unsubAnn = onSnapshot(annQuery, (snap) => {
      const items = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setAnnouncements(items);
    });

    return () => {
      unsubUsers();
      unsubTx();
      unsubAnn();
    };
  }, [user]);

  // Load Login History for selected customer in Detail Modal
  useEffect(() => {
    if (!user || !selectedUserId) {
      setSelectedUserLogins([]);
      return;
    }

    setLoadingLogins(true);
    const loginQuery = query(
      collection(db, "users", selectedUserId, "login_history"),
      orderBy("timestamp", "desc"),
      limit(15)
    );

    const unsub = onSnapshot(
      loginQuery,
      (snap) => {
        setSelectedUserLogins(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
        setLoadingLogins(false);
      },
      () => {
        setSelectedUserLogins([]);
        setLoadingLogins(false);
      }
    );

    return () => unsub();
  }, [user, selectedUserId]);

  const selectedUser = useMemo(
    () => usersList.find((u) => u.id === selectedUserId) || null,
    [usersList, selectedUserId]
  );

  const stats = useMemo(() => {
    let totalUsd = 0;
    let totalKhr = 0;
    let frozenCards = 0;
    for (const u of usersList) {
      totalUsd += Number(u.balance || 0);
      totalKhr += Number(u.balanceKhr || 0);
      if (u.virtualCardFrozen) frozenCards++;
    }
    return {
      totalUsers: usersList.length,
      totalUsd,
      totalKhr,
      frozenCards,
      totalTx: transactions.length,
    };
  }, [usersList, transactions]);

  const analytics = useMemo(() => {
    const typeMap = {};
    let usdCount = 0;
    let khrCount = 0;
    let fxCount = 0;

    const days = [];
    const dayCounts = {};
    for (let i = 6; i >= 0; i--) {
      const d = new Date();
      d.setDate(d.getDate() - i);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(
        d.getDate()
      ).padStart(2, "0")}`;
      const label = `${String(d.getDate()).padStart(2, "0")}/${String(
        d.getMonth() + 1
      ).padStart(2, "0")}`;
      days.push({ key, label });
      dayCounts[key] = 0;
    }

    for (const tx of transactions) {
      const rawType = String(tx.type || "transfer").toLowerCase();
      if (!typeMap[rawType]) {
        typeMap[rawType] = { type: rawType, count: 0, usd: 0, khr: 0 };
      }
      typeMap[rawType].count += 1;

      const amt = Number(tx.amount || 0);
      if (rawType === "exchange") {
        fxCount += 1;
        if (String(tx.fromCurrency).toUpperCase() === "USD") typeMap[rawType].usd += amt;
        if (String(tx.fromCurrency).toUpperCase() === "KHR") typeMap[rawType].khr += amt;
      } else if (String(tx.currency || "USD").toUpperCase() === "KHR") {
        khrCount += 1;
        typeMap[rawType].khr += amt;
      } else {
        usdCount += 1;
        typeMap[rawType].usd += amt;
      }

      if (tx.timestamp && tx.timestamp.toDate) {
        const dt = tx.timestamp.toDate();
        const k = `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, "0")}-${String(
          dt.getDate()
        ).padStart(2, "0")}`;
        if (k in dayCounts) {
          dayCounts[k] += 1;
        }
      }
    }

    const total = transactions.length || 1;
    const byType = Object.values(typeMap)
      .sort((a, b) => b.count - a.count)
      .map((item) => {
        const meta = TX_TYPE_META[item.type] || {
          label: item.type.toUpperCase(),
          color: "#475569",
        };
        return {
          ...item,
          label: meta.label,
          color: meta.color,
          percent: Math.round((item.count / total) * 100),
        };
      });

    const dailySeries = days.map((d) => ({
      ...d,
      count: dayCounts[d.key] || 0,
    }));
    const maxDaily = Math.max(1, ...dailySeries.map((d) => d.count));

    return {
      byType,
      dailySeries,
      maxDaily,
      usdCount,
      khrCount,
      fxCount,
      usdPct: Math.round((usdCount / total) * 100),
      khrPct: Math.round((khrCount / total) * 100),
      fxPct: Math.round((fxCount / total) * 100),
    };
  }, [transactions]);

  const filteredUsers = useMemo(() => {
    const q = userSearch.trim().toLowerCase();
    if (!q) return usersList;
    return usersList.filter((u) =>
      [u.fullName, u.phone, u.accountNumber, u.accountNumberKhr, u.referralCode].some(
        (v) => String(v || "").toLowerCase().includes(q)
      )
    );
  }, [usersList, userSearch]);

  const filteredTransactions = useMemo(() => {
    const q = txSearch.trim().toLowerCase();
    return transactions.filter((tx) => {
      if (txCurrencyFilter !== "ALL") {
        const cur = String(tx.currency || "USD").toUpperCase();
        const fromCur = String(tx.fromCurrency || "").toUpperCase();
        const toCur = String(tx.toCurrency || "").toUpperCase();
        if (cur !== txCurrencyFilter && fromCur !== txCurrencyFilter && toCur !== txCurrencyFilter) {
          return false;
        }
      }
      if (!q) return true;
      return [
        tx.senderName,
        tx.receiverName,
        tx.senderAccount,
        tx.receiverAccount,
        tx.type,
        tx.note,
      ].some((v) => String(v || "").toLowerCase().includes(q));
    });
  }, [transactions, txCurrencyFilter, txSearch]);

  // Export Transactions as Native Excel (.xlsx)
  function handleExportTransactionsExcel() {
    const headers = [
      "ល.រ (No.)",
      "ប្រភេទ (Type)",
      "រូបិយប័ណ្ណ (Currency)",
      "ទឹកប្រាក់ (Amount)",
      "ទឹកប្រាក់ទទួលបាន (Received)",
      "រូបិយប័ណ្ណទទួល (To Currency)",
      "អ្នកផ្ញើ (Sender Name)",
      "គណនីអ្នកផ្ញើ (Sender Account)",
      "អ្នកទទួល (Receiver Name)",
      "គណនីអ្នកទទួល (Receiver Account)",
      "កំណត់ចំណាំ (Note)",
      "កាលបរិច្ឆេទ (Date & Time)",
      "លេខសម្គាល់ (Transaction ID)",
    ];
    const colWidths = [8, 18, 14, 16, 18, 16, 22, 18, 22, 18, 34, 20, 26];

    const rows = filteredTransactions.map((tx, idx) => [
      idx + 1,
      String(tx.type || "transfer").toUpperCase(),
      tx.type === "exchange" ? String(tx.fromCurrency || "") : String(tx.currency || "USD"),
      Number(tx.amount || 0),
      tx.receivedAmount !== undefined && tx.receivedAmount !== null
        ? Number(tx.receivedAmount)
        : "",
      String(tx.toCurrency || ""),
      String(tx.senderName || "-"),
      String(tx.senderAccount || "-"),
      String(tx.receiverName || tx.provider || "-"),
      String(tx.receiverAccount || "-"),
      String(tx.note || ""),
      formatDate(tx.timestamp),
      String(tx.id),
    ]);

    const today = new Date().toISOString().slice(0, 10);
    downloadExcel(
      `mybank-transactions-${today}.xlsx`,
      "Transactions",
      headers,
      rows,
      colWidths
    );
    setStatusBanner(`បានទាញយកឯកសារ Excel ប្រតិបត្តិការចំនួន ${rows.length} ជួររួចរាល់!`);
  }

  // Export Customers as Native Excel (.xlsx)
  function handleExportUsersExcel() {
    const headers = [
      "ល.រ (No.)",
      "ឈ្មោះអតិថិជន (Full Name)",
      "លេខទូរសព្ទ (Phone)",
      "តួនាទី (Role)",
      "លេខគណនី USD",
      "សមតុល្យ USD ($)",
      "លេខគណនី KHR",
      "សមតុល្យ KHR (៛)",
      "ស្ថានភាពកាត (Card Status)",
      "កម្រិតផ្ទេរប្រចាំថ្ងៃ ($)",
      "ពិន្ទុ Rewards",
      "កូដណែនាំ (Referral Code)",
      "User UID",
    ];
    const colWidths = [8, 22, 16, 12, 16, 16, 16, 18, 16, 18, 14, 18, 30];

    const rows = filteredUsers.map((u, idx) => [
      idx + 1,
      String(u.fullName || "-"),
      String(u.phone || "-"),
      String(u.role || "user").toUpperCase(),
      String(u.accountNumber || "-"),
      Number(u.balance || 0),
      String(u.accountNumberKhr || "-"),
      Math.round(Number(u.balanceKhr || 0)),
      u.virtualCardFrozen ? "Frozen (បង្កក)" : "Active (ដំណើរការ)",
      Number(u.dailyTransferLimitUsd || 0),
      Number(u.rewardPoints || 0),
      String(u.referralCode || "-"),
      String(u.id),
    ]);

    const today = new Date().toISOString().slice(0, 10);
    downloadExcel(
      `mybank-customers-${today}.xlsx`,
      "Customers",
      headers,
      rows,
      colWidths
    );
    setStatusBanner(`បានទាញយកឯកសារ Excel បញ្ជីអតិថិជនចំនួន ${rows.length} គណនីរួចរាល់!`);
  }

  async function handleLogin(e) {
    e.preventDefault();
    setLoginError("");
    const raw = phoneInput.replace(/\s+/g, "").trim();
    if (!raw || !passwordInput) {
      setLoginError("សូមបញ្ចូលលេខទូរសព្ទ និងពាក្យសម្ងាត់");
      return;
    }
    const email = raw.includes("@") ? raw : `${raw}@${EMAIL_DOMAIN}`;
    setIsLoggingIn(true);
    try {
      const cred = await signInWithEmailAndPassword(auth, email, passwordInput);
      const snap = await getDoc(doc(db, "users", cred.user.uid));
      if (!snap.exists() || snap.data()?.role !== "admin") {
        await signOut(auth);
        setLoginError(
          "គណនីរបស់អ្នកមិនមានសិទ្ធិជា Admin ទេ! សូមកំណត់ role = 'admin' ក្នុង Firestore ជាមុនសិន។"
        );
      }
    } catch {
      setLoginError("លេខទូរសព្ទ ឬពាក្យសម្ងាត់មិនត្រឹមត្រូវទេ");
    } finally {
      setIsLoggingIn(false);
    }
  }

  async function toggleFreezeCard(targetUser) {
    const nextState = !targetUser.virtualCardFrozen;
    await updateDoc(doc(db, "users", targetUser.id), {
      virtualCardFrozen: nextState,
    });
    setStatusBanner(
      nextState
        ? `បានបង្កកកាតនិម្មិតរបស់ ${targetUser.fullName}`
        : `បានបើកដំណើរការកាតរបស់ ${targetUser.fullName} ឡើងវិញ`
    );
  }

  async function handleResetPin(targetUser) {
    const ok = confirm(
      `តើអ្នកពិតជាចង់កំណត់លេខ PIN របស់ "${targetUser.fullName}" ឡើងវិញ (Reset PIN) មែនទេ?\n(App Lock នឹងត្រូវបិទបណ្តោះអាសន្ន ដើម្បីឱ្យអតិថិជនអាចកំណត់ PIN ថ្មីបាន)`
    );
    if (!ok) return;

    try {
      await updateDoc(doc(db, "users", targetUser.id), {
        pin: "",
        appLockEnabled: false,
      });
      setStatusBanner(`បានកំណត់លេខ PIN របស់ ${targetUser.fullName} ឡើងវិញរួចរាល់!`);
    } catch (err) {
      alert("មិនអាច Reset PIN បានទេ៖ " + err.message);
    }
  }

  async function handleToggleAdminRole(targetUser) {
    if (targetUser.id === user?.uid) {
      alert("អ្នកមិនអាចដកសិទ្ធិ Admin ពីគណនីខ្លួនឯងបានទេ!");
      return;
    }
    const nextRole = targetUser.role === "admin" ? "user" : "admin";
    const ok = confirm(
      nextRole === "admin"
        ? `ផ្តល់សិទ្ធិ Admin ដល់ "${targetUser.fullName}" មែនទេ?`
        : `ដកសិទ្ធិ Admin ពី "${targetUser.fullName}" មែនទេ?`
    );
    if (!ok) return;

    await updateDoc(doc(db, "users", targetUser.id), { role: nextRole });
    setStatusBanner(
      nextRole === "admin"
        ? `បានផ្តល់សិទ្ធិ Admin ដល់ ${targetUser.fullName}`
        : `បានដកសិទ្ធិ Admin ពី ${targetUser.fullName}`
    );
  }

  async function handleAdminDeposit(e) {
    e.preventDefault();
    const amt = parseFloat(depositAmount);
    if (!depositTarget || isNaN(amt) || amt <= 0) return;

    setIsDepositing(true);
    try {
      const isKhr = depositCurrency === "KHR";
      const balanceField = isKhr ? "balanceKhr" : "balance";
      const receiverAcc =
        isKhr && depositTarget.accountNumberKhr
          ? depositTarget.accountNumberKhr
          : depositTarget.accountNumber || "";

      await updateDoc(doc(db, "users", depositTarget.id), {
        [balanceField]: increment(amt),
      });

      await addDoc(collection(db, "transactions"), {
        type: "deposit",
        currency: depositCurrency,
        amount: amt,
        senderId: "ADMIN",
        senderName: "My Bank Admin",
        senderAccount: "MYBANK-HQ",
        receiverId: depositTarget.id,
        receiverName: depositTarget.fullName || "Customer",
        receiverAccount: receiverAcc,
        participants: [depositTarget.id],
        pointsClaimed: true,
        note: `ដាក់ប្រាក់ដោយបុគ្គលិកធនាគារ (${depositCurrency})`,
        timestamp: serverTimestamp(),
      });

      setStatusBanner(
        `បានដាក់ប្រាក់ ${isKhr ? formatKhr(amt) : `$${amt.toFixed(2)}`} ជូន ${depositTarget.fullName
        } រួចរាល់!`
      );
      setDepositTarget(null);
      setDepositAmount("");
    } catch (err) {
      alert("មានបញ្ហា៖ " + err.message);
    } finally {
      setIsDepositing(false);
    }
  }

  async function handleAdminWithdraw(e) {
    e.preventDefault();
    const amt = parseFloat(withdrawAmount);
    if (!selectedUser || isNaN(amt) || amt <= 0) return;

    const isKhr = withdrawCurrency === "KHR";
    const currentBal = Number(isKhr ? selectedUser.balanceKhr || 0 : selectedUser.balance || 0);
    if (amt > currentBal) {
      alert(
        `សមតុល្យមិនគ្រប់គ្រាន់ទេ! សមតុល្យបច្ចុប្បន្ន៖ ${isKhr ? formatKhr(currentBal) : `$${currentBal.toFixed(2)}`
        }`
      );
      return;
    }

    setIsWithdrawing(true);
    try {
      const balanceField = isKhr ? "balanceKhr" : "balance";
      const senderAcc =
        isKhr && selectedUser.accountNumberKhr
          ? selectedUser.accountNumberKhr
          : selectedUser.accountNumber || "";

      await updateDoc(doc(db, "users", selectedUser.id), {
        [balanceField]: increment(-amt),
      });

      await addDoc(collection(db, "transactions"), {
        type: "withdraw",
        currency: withdrawCurrency,
        amount: amt,
        senderId: selectedUser.id,
        senderName: selectedUser.fullName || "Customer",
        senderAccount: senderAcc,
        receiverId: "ADMIN",
        receiverName: "My Bank Admin",
        receiverAccount: "MYBANK-HQ",
        participants: [selectedUser.id],
        pointsClaimed: true,
        note:
          withdrawNote.trim() ||
          `ដកប្រាក់ / កែតម្រូវសមតុល្យដោយ Admin (${withdrawCurrency})`,
        timestamp: serverTimestamp(),
      });

      setStatusBanner(
        `បានដកប្រាក់ ${isKhr ? formatKhr(amt) : `$${amt.toFixed(2)}`} ពីគណនី ${selectedUser.fullName
        } រួចរាល់!`
      );
      setWithdrawAmount("");
      setWithdrawNote("");
    } catch (err) {
      alert("មានបញ្ហា៖ " + err.message);
    } finally {
      setIsWithdrawing(false);
    }
  }

  async function handlePublishAnnouncement(e) {
    e.preventDefault();
    if (!titleKm.trim() || !bodyKm.trim()) return;

    setIsPublishing(true);
    try {
      await addDoc(collection(db, "announcements"), {
        tag: tag.trim() || "សេចក្តីប្រកាស",
        titleKm: titleKm.trim(),
        titleEn: titleEn.trim() || titleKm.trim(),
        bodyKm: bodyKm.trim(),
        bodyEn: bodyEn.trim() || bodyKm.trim(),
        createdAt: serverTimestamp(),
      });
      setTitleKm("");
      setTitleEn("");
      setBodyKm("");
      setBodyEn("");
      setStatusBanner("បានបង្ហោះសេចក្តីប្រកាសទៅកាន់កម្មវិធីទូរសព្ទទាំងអស់រួចរាល់!");
    } catch (err) {
      alert("មិនអាចបង្ហោះបានទេ (សូមពិនិត្យ Firestore Rules)៖ " + err.message);
    } finally {
      setIsPublishing(false);
    }
  }

  async function handleDeleteAnnouncement(id) {
    if (!confirm("តើអ្នកពិតជាចង់លុបសេចក្តីប្រកាសនេះមែនទេ?")) return;
    await deleteDoc(doc(db, "announcements", id));
  }

  if (authLoading) {
    return (
      <div className="login-wrapper">
        <p style={{ color: "#fff", fontWeight: 600 }}>កំពុងផ្ទៀងផ្ទាត់សិទ្ធិ Admin...</p>
      </div>
    );
  }

  if (!user) {
    return (
      <div className="login-wrapper">
        <form className="login-card" onSubmit={handleLogin}>
          <div className="login-logo">
            <Building2 size={28} />
          </div>
          <h2 style={{ textAlign: "center", fontSize: 21, marginBottom: 4 }}>
            My Bank Admin Portal
          </h2>
          <p
            style={{
              textAlign: "center",
              color: "#64748b",
              fontSize: 13,
              marginBottom: 20,
            }}
          >
            ចូលគ្រប់គ្រងប្រព័ន្ធធនាគារ (សម្រាប់តែគណនី Admin)
          </p>

          {loginError && <div className="alert-error">{loginError}</div>}

          <div style={{ marginBottom: 14 }}>
            <label className="label">លេខទូរសព្ទ ឬ អ៊ីមែលគណនី Admin</label>
            <input
              className="input"
              placeholder="012345678"
              value={phoneInput}
              onChange={(e) => setPhoneInput(e.target.value)}
            />
          </div>

          <div style={{ marginBottom: 20 }}>
            <label className="label">ពាក្យសម្ងាត់ (Password)</label>
            <input
              className="input"
              type="password"
              placeholder="••••••••"
              value={passwordInput}
              onChange={(e) => setPasswordInput(e.target.value)}
            />
          </div>

          <button
            className="btn btn-primary"
            style={{ width: "100%", padding: "12px" }}
            disabled={isLoggingIn}
          >
            <Lock size={16} />
            {isLoggingIn ? "កំពុងផ្ទៀងផ្ទាត់..." : "ចូលផ្ទាំងគ្រប់គ្រង"}
          </button>
        </form>
      </div>
    );
  }

  return (
    <div className="app-shell">
      <header className="topbar">
        <div className="brand">
          <Building2 size={26} />
          <div>
            <h1>MY BANK — ADMIN DASHBOARD</h1>
            <span>ប្រព័ន្ធគ្រប់គ្រងធនាគារឌីជីថលពេលជាក់ស្តែង</span>
          </div>
        </div>
        <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
          <span
            style={{
              display: "inline-flex",
              alignItems: "center",
              gap: 6,
              fontSize: 13,
              color: "#e0f2fe",
            }}
          >
            <ShieldCheck size={16} />
            {adminProfile?.fullName || user.email}
          </span>
          <button
            className="btn btn-outline"
            style={{ padding: "7px 12px" }}
            onClick={() => signOut(auth)}
          >
            <LogOut size={15} />
            ចាកចេញ
          </button>
        </div>
      </header>

      {/* 4 Separate Pages / Navigation Tabs */}
      <nav className="nav-tabs">
        <button
          className={`nav-tab ${activeTab === "analytics" ? "active" : ""}`}
          onClick={() => setActiveTab("analytics")}
        >
          <PieChart size={17} />
          ទិដ្ឋភាពទូទៅ & វិភាគ
        </button>
        <button
          className={`nav-tab ${activeTab === "transactions" ? "active" : ""}`}
          onClick={() => setActiveTab("transactions")}
        >
          <Activity size={17} />
          ប្រតិបត្តិការ ({stats.totalTx})
        </button>
        <button
          className={`nav-tab ${activeTab === "users" ? "active" : ""}`}
          onClick={() => setActiveTab("users")}
        >
          <Users size={17} />
          គ្រប់គ្រងអតិថិជន ({stats.totalUsers})
        </button>
        <button
          className={`nav-tab ${activeTab === "announcements" ? "active" : ""}`}
          onClick={() => setActiveTab("announcements")}
        >
          <BellRing size={17} />
          សេចក្តីប្រកាស ({announcements.length})
        </button>
      </nav>

      <main className="main-container">
        {statusBanner && (
          <div
            className="alert-success"
            style={{
              display: "flex",
              justifyContent: "space-between",
              alignItems: "center",
            }}
          >
            <span>{statusBanner}</span>
            <button
              onClick={() => setStatusBanner("")}
              style={{
                border: "none",
                background: "transparent",
                cursor: "pointer",
                fontWeight: 700,
              }}
            >
              ✕
            </button>
          </div>
        )}

        {/* PAGE 1: OVERVIEW KPI CARDS & ANALYTICS CHARTS */}
        {activeTab === "analytics" && (
          <>
            <div className="kpi-grid">
              <div className="kpi-card">
                <div
                  className="kpi-icon"
                  style={{ background: "#e0f2fe", color: "#0284c7" }}
                >
                  <Users size={22} />
                </div>
                <div>
                  <div className="kpi-label">អតិថិជនសរុប</div>
                  <div className="kpi-value">{stats.totalUsers} គណនី</div>
                </div>
              </div>

              <div className="kpi-card">
                <div
                  className="kpi-icon"
                  style={{ background: "#dcfce7", color: "#16a34a" }}
                >
                  <DollarSign size={22} />
                </div>
                <div>
                  <div className="kpi-label">សមតុល្យ USD សរុប</div>
                  <div className="kpi-value">${stats.totalUsd.toFixed(2)}</div>
                </div>
              </div>

              <div className="kpi-card">
                <div
                  className="kpi-icon"
                  style={{ background: "#fee2e2", color: "#dc2626" }}
                >
                  <Wallet size={22} />
                </div>
                <div>
                  <div className="kpi-label">សមតុល្យ KHR សរុប</div>
                  <div className="kpi-value">{formatKhr(stats.totalKhr)}</div>
                </div>
              </div>

              <div className="kpi-card">
                <div
                  className="kpi-icon"
                  style={{ background: "#f3e8ff", color: "#7c3aed" }}
                >
                  <Activity size={22} />
                </div>
                <div>
                  <div className="kpi-label">ប្រតិបត្តិការសរុប</div>
                  <div className="kpi-value">{stats.totalTx} ប្រតិបត្តិការ</div>
                </div>
              </div>
            </div>

            <div className="analytics-grid">
              <div className="panel" style={{ marginBottom: 0 }}>
                <div className="panel-header">
                  <h2 className="panel-title">
                    <PieChart size={18} color="#005b96" />
                    វិភាគប្រតិបត្តិការតាមប្រភេទ
                  </h2>
                  <span style={{ fontSize: 12, color: "#64748b" }}>
                    សរុប {stats.totalTx} ប្រតិបត្តិការ
                  </span>
                </div>

                {analytics.byType.length === 0 ? (
                  <p style={{ color: "#94a3b8", fontSize: 13 }}>មិនទាន់មានទិន្នន័យវិភាគ</p>
                ) : (
                  analytics.byType.map((item) => (
                    <div className="chart-row" key={item.type}>
                      <div className="chart-row-head">
                        <span style={{ fontWeight: 600 }}>{item.label}</span>
                        <span style={{ color: "#475569", fontSize: 12 }}>
                          <strong>{item.count}</strong> ({item.percent}%)
                          {item.usd > 0 ? ` • $${item.usd.toFixed(2)}` : ""}
                          {item.khr > 0 ? ` • ${formatKhr(item.khr)}` : ""}
                        </span>
                      </div>
                      <div className="chart-track">
                        <div
                          className="chart-fill"
                          style={{
                            width: `${Math.max(item.percent, 4)}%`,
                            backgroundColor: item.color,
                          }}
                        />
                      </div>
                    </div>
                  ))
                )}
              </div>

              <div className="panel" style={{ marginBottom: 0 }}>
                <div className="panel-header">
                  <h2 className="panel-title">
                    <TrendingUp size={18} color="#16a34a" />
                    សកម្មភាព ៧ ថ្ងៃចុងក្រោយ
                  </h2>
                  <span style={{ fontSize: 12, color: "#64748b" }}>ចំនួនប្រតិបត្តិការ/ថ្ងៃ</span>
                </div>

                <div className="bar-chart-wrap">
                  {analytics.dailySeries.map((day) => {
                    const heightPct = Math.round((day.count / analytics.maxDaily) * 100);
                    return (
                      <div className="bar-col" key={day.key}>
                        <span className="bar-count">{day.count}</span>
                        <div
                          className="bar-stick"
                          style={{
                            height: day.count === 0 ? "6px" : `${Math.max(heightPct, 12)}%`,
                            opacity: day.count === 0 ? 0.25 : 1,
                          }}
                          title={`${day.label}: ${day.count} ប្រតិបត្តិការ`}
                        />
                        <span className="bar-date">{day.label}</span>
                      </div>
                    );
                  })}
                </div>

                <div style={{ marginTop: 16 }}>
                  <div style={{ fontSize: 12.5, fontWeight: 700, color: "#334155" }}>
                    សមាមាត្ររូបិយប័ណ្ណប្រតិបត្តិការ (USD / KHR / FX)
                  </div>
                  <div className="ratio-bar">
                    {analytics.usdPct > 0 && (
                      <div
                        style={{
                          width: `${analytics.usdPct}%`,
                          background: "#0284c7",
                        }}
                      />
                    )}
                    {analytics.khrPct > 0 && (
                      <div
                        style={{
                          width: `${analytics.khrPct}%`,
                          background: "#dc2626",
                        }}
                      />
                    )}
                    {analytics.fxPct > 0 && (
                      <div
                        style={{
                          width: `${analytics.fxPct}%`,
                          background: "#7c3aed",
                        }}
                      />
                    )}
                  </div>
                  <div className="ratio-legend">
                    <span>
                      <i className="legend-dot" style={{ background: "#0284c7" }} />
                      USD: <strong>{analytics.usdCount}</strong> ({analytics.usdPct}%)
                    </span>
                    <span>
                      <i className="legend-dot" style={{ background: "#dc2626" }} />
                      KHR: <strong>{analytics.khrCount}</strong> ({analytics.khrPct}%)
                    </span>
                    <span>
                      <i className="legend-dot" style={{ background: "#7c3aed" }} />
                      FX: <strong>{analytics.fxCount}</strong> ({analytics.fxPct}%)
                    </span>
                  </div>
                </div>
              </div>
            </div>
          </>
        )}

        {/* PAGE 2: LIVE TRANSACTIONS + EXCEL EXPORT */}
        {activeTab === "transactions" && (
          <div className="panel">
            <div className="panel-header">
              <h2 className="panel-title">
                ប្រតិបត្តិការធនាគារពេលជាក់ស្តែង ({filteredTransactions.length})
              </h2>
              <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                {["ALL", "USD", "KHR"].map((cur) => (
                  <button
                    key={cur}
                    className={`btn ${txCurrencyFilter === cur ? "btn-primary" : "btn-outline"
                      }`}
                    onClick={() => setTxCurrencyFilter(cur)}
                  >
                    {cur}
                  </button>
                ))}
                <div style={{ position: "relative", minWidth: 210 }}>
                  <input
                    className="input"
                    placeholder="ស្វែងរកឈ្មោះ ឬលេខគណនី..."
                    value={txSearch}
                    onChange={(e) => setTxSearch(e.target.value)}
                  />
                </div>
                <button
                  type="button"
                  className="btn btn-success"
                  onClick={handleExportTransactionsExcel}
                  disabled={filteredTransactions.length === 0}
                >
                  <Download size={15} />
                  ទាញយក Excel (.xlsx)
                </button>
              </div>
            </div>

            <div className="table-wrap">
              <table>
                <thead>
                  <tr>
                    <th>ប្រភេទ</th>
                    <th>អ្នកផ្ញើ</th>
                    <th>អ្នកទទួល / សេវាកម្ម</th>
                    <th>ទឹកប្រាក់</th>
                    <th>រូបិយប័ណ្ណ</th>
                    <th>កាលបរិច្ឆេទ</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredTransactions.map((tx) => {
                    const isKhr = tx.currency === "KHR";
                    const amtText =
                      tx.type === "exchange"
                        ? `${tx.amount} ${tx.fromCurrency} → ${tx.receivedAmount} ${tx.toCurrency}`
                        : isKhr
                          ? formatKhr(tx.amount)
                          : `$${Number(tx.amount || 0).toFixed(2)}`;

                    return (
                      <tr key={tx.id}>
                        <td style={{ fontWeight: 700, textTransform: "uppercase" }}>
                          {tx.type || "transfer"}
                        </td>
                        <td>
                          <div>{tx.senderName || "-"}</div>
                          <small style={{ color: "#64748b" }}>
                            {tx.senderAccount || ""}
                          </small>
                        </td>
                        <td>
                          <div>{tx.receiverName || tx.provider || "-"}</div>
                          <small style={{ color: "#64748b" }}>
                            {tx.receiverAccount || tx.note || ""}
                          </small>
                        </td>
                        <td style={{ fontWeight: 800, color: "#005b96" }}>
                          {amtText}
                        </td>
                        <td>
                          <span
                            className={`badge ${isKhr ? "badge-khr" : "badge-usd"
                              }`}
                          >
                            {tx.type === "exchange" ? "FX" : tx.currency || "USD"}
                          </span>
                        </td>
                        <td style={{ color: "#64748b", fontSize: 12.5 }}>
                          {formatDate(tx.timestamp)}
                        </td>
                      </tr>
                    );
                  })}
                  {filteredTransactions.length === 0 && (
                    <tr>
                      <td
                        colSpan={6}
                        style={{ textAlign: "center", padding: 28, color: "#94a3b8" }}
                      >
                        មិនមានទិន្នន័យប្រតិបត្តិការទេ
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* PAGE 3: USERS MANAGEMENT + EXCEL EXPORT */}
        {activeTab === "users" && (
          <div className="panel">
            <div className="panel-header">
              <h2 className="panel-title">
                បញ្ជីគណនីអតិថិជនទាំងអស់ (ចុចលើឈ្មោះដើម្បីមើលព័ត៌មានលម្អិត)
              </h2>
              <div style={{ display: "flex", alignItems: "center", gap: 8, flexWrap: "wrap" }}>
                <div style={{ display: "flex", alignItems: "center", gap: 8, minWidth: 250 }}>
                  <Search size={17} color="#64748b" />
                  <input
                    className="input"
                    placeholder="ស្វែងរកឈ្មោះ លេខទូរសព្ទ ឬលេខគណនី..."
                    value={userSearch}
                    onChange={(e) => setUserSearch(e.target.value)}
                  />
                </div>
                <button
                  type="button"
                  className="btn btn-success"
                  onClick={handleExportUsersExcel}
                  disabled={filteredUsers.length === 0}
                >
                  <Download size={15} />
                  ទាញយក Excel (.xlsx)
                </button>
              </div>
            </div>

            {depositTarget && (
              <form
                onSubmit={handleAdminDeposit}
                style={{
                  background: "#f0f9ff",
                  border: "1px solid #bae6fd",
                  borderRadius: 14,
                  padding: 16,
                  marginBottom: 16,
                  display: "flex",
                  flexWrap: "wrap",
                  alignItems: "flex-end",
                  gap: 12,
                }}
              >
                <div style={{ flex: "1 1 200px" }}>
                  <label className="label">
                    ដាក់ប្រាក់ជូន៖ <strong>{depositTarget.fullName}</strong>
                  </label>
                  <select
                    className="select"
                    value={depositCurrency}
                    onChange={(e) => setDepositCurrency(e.target.value)}
                  >
                    <option value="USD">USD ($) — {depositTarget.accountNumber}</option>
                    <option value="KHR">
                      KHR (៛) — {depositTarget.accountNumberKhr || "គណនីរៀល"}
                    </option>
                  </select>
                </div>
                <div style={{ flex: "1 1 180px" }}>
                  <label className="label">ចំនួនទឹកប្រាក់</label>
                  <input
                    className="input"
                    type="number"
                    step="any"
                    placeholder={depositCurrency === "USD" ? "100" : "400000"}
                    value={depositAmount}
                    onChange={(e) => setDepositAmount(e.target.value)}
                    required
                  />
                </div>
                <div style={{ display: "flex", gap: 8 }}>
                  <button
                    type="submit"
                    className="btn btn-success"
                    disabled={isDepositing}
                  >
                    <PlusCircle size={16} />
                    {isDepositing ? "កំពុងបញ្ចូល..." : "បញ្ជាក់ដាក់ប្រាក់"}
                  </button>
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() => setDepositTarget(null)}
                  >
                    បោះបង់
                  </button>
                </div>
              </form>
            )}

            <div className="table-wrap">
              <table>
                <thead>
                  <tr>
                    <th>ឈ្មោះអតិថិជន</th>
                    <th>លេខគណនី USD / KHR</th>
                    <th>សមតុល្យ USD</th>
                    <th>សមតុល្យ KHR</th>
                    <th>កាតនិម្មិត</th>
                    <th>សកម្មភាព</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredUsers.map((u) => (
                    <tr key={u.id}>
                      <td>
                        <div style={{ display: "flex", alignItems: "center", gap: 6 }}>
                          <button
                            type="button"
                            className="user-link"
                            onClick={() => {
                              setSelectedUserId(u.id);
                              setWithdrawCurrency("USD");
                              setWithdrawAmount("");
                              setWithdrawNote("");
                            }}
                          >
                            {u.fullName || "-"}
                          </button>
                          {u.role === "admin" && (
                            <span className="badge badge-admin">ADMIN</span>
                          )}
                        </div>
                        <small style={{ color: "#64748b" }}>
                          {u.phone} {u.referralCode ? `• ${u.referralCode}` : ""}
                        </small>
                      </td>
                      <td>
                        <div>
                          <span className="badge badge-usd">USD</span>{" "}
                          <strong>{u.accountNumber || "-"}</strong>
                        </div>
                        <div style={{ marginTop: 4 }}>
                          <span className="badge badge-khr">KHR</span>{" "}
                          <strong>{u.accountNumberKhr || "-"}</strong>
                        </div>
                      </td>
                      <td style={{ fontWeight: 700, color: "#15803d" }}>
                        ${Number(u.balance || 0).toFixed(2)}
                      </td>
                      <td style={{ fontWeight: 700, color: "#0369a1" }}>
                        {formatKhr(u.balanceKhr)}
                      </td>
                      <td>
                        {u.virtualCardFrozen ? (
                          <span className="badge badge-frozen">កំពុងបង្កក</span>
                        ) : (
                          <span className="badge badge-active">ដំណើរការ</span>
                        )}
                      </td>
                      <td>
                        <div style={{ display: "flex", gap: 6, flexWrap: "wrap" }}>
                          <button
                            className="btn btn-outline"
                            style={{ padding: "6px 10px", fontSize: 12 }}
                            onClick={() => {
                              setSelectedUserId(u.id);
                              setWithdrawCurrency("USD");
                              setWithdrawAmount("");
                              setWithdrawNote("");
                            }}
                          >
                            <Eye size={14} />
                            លម្អិត
                          </button>
                          <button
                            className="btn btn-success"
                            style={{ padding: "6px 10px", fontSize: 12 }}
                            onClick={() => {
                              setDepositTarget(u);
                              setDepositCurrency("USD");
                            }}
                          >
                            <ArrowDownLeft size={14} />
                            ដាក់ប្រាក់
                          </button>
                          <button
                            className={`btn ${u.virtualCardFrozen ? "btn-primary" : "btn-warning"
                              }`}
                            style={{ padding: "6px 10px", fontSize: 12 }}
                            onClick={() => toggleFreezeCard(u)}
                          >
                            {u.virtualCardFrozen ? (
                              <>
                                <Unlock size={14} /> បើកកាត
                              </>
                            ) : (
                              <>
                                <Snowflake size={14} /> បង្កកកាត
                              </>
                            )}
                          </button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* PAGE 4: ANNOUNCEMENTS PUBLISHER */}
        {activeTab === "announcements" && (
          <>
            <form className="panel" onSubmit={handlePublishAnnouncement}>
              <h2 className="panel-title" style={{ marginBottom: 14 }}>
                បង្ហោះសេចក្តីប្រកាសថ្មីទៅកាន់ App ទូរសព្ទ
              </h2>
              <div className="form-grid">
                <div>
                  <label className="label">ប្រភេទស្លាក (Tag)</label>
                  <select
                    className="select"
                    value={tag}
                    onChange={(e) => setTag(e.target.value)}
                  >
                    <option value="សេចក្តីប្រកាស">សេចក្តីប្រកាស (Notice)</option>
                    <option value="ប្រូម៉ូសិនពិសេស">ប្រូម៉ូសិនពិសេស (Promo)</option>
                    <option value="មុខងារថ្មី">មុខងារថ្មី (New Feature)</option>
                    <option value="ថែទាំប្រព័ន្ធ">ថែទាំប្រព័ន្ធ (Maintenance)</option>
                  </select>
                </div>
                <div>
                  <label className="label">ចំណងជើង (ភាសាខ្មែរ) *</label>
                  <input
                    className="input"
                    placeholder="ឧ. ប្រូម៉ូសិនការប្រាក់បញ្ញើ 7.5%/ឆ្នាំ"
                    value={titleKm}
                    onChange={(e) => setTitleKm(e.target.value)}
                    required
                  />
                </div>
                <div>
                  <label className="label">ចំណងជើង (English)</label>
                  <input
                    className="input"
                    placeholder="e.g. Fixed Deposit Promo 7.5% p.a."
                    value={titleEn}
                    onChange={(e) => setTitleEn(e.target.value)}
                  />
                </div>
              </div>

              <div className="form-grid">
                <div>
                  <label className="label">ខ្លឹមសារលម្អិត (ភាសាខ្មែរ) *</label>
                  <textarea
                    className="textarea"
                    rows={3}
                    placeholder="សរសេរព័ត៌មានលម្អិតសម្រាប់អតិថិជន..."
                    value={bodyKm}
                    onChange={(e) => setBodyKm(e.target.value)}
                    required
                  />
                </div>
                <div>
                  <label className="label">ខ្លឹមសារលម្អិត (English)</label>
                  <textarea
                    className="textarea"
                    rows={3}
                    placeholder="Write details in English..."
                    value={bodyEn}
                    onChange={(e) => setBodyEn(e.target.value)}
                  />
                </div>
              </div>

              <button
                type="submit"
                className="btn btn-primary"
                disabled={isPublishing}
              >
                <Send size={16} />
                {isPublishing ? "កំពុងបង្ហោះ..." : "បង្ហោះសេចក្តីប្រកាសឥឡូវនេះ"}
              </button>
            </form>

            <div className="panel">
              <h2 className="panel-title" style={{ marginBottom: 14 }}>
                សេចក្តីប្រកាសដែលបានបង្ហោះ ({announcements.length})
              </h2>
              <div className="table-wrap">
                <table>
                  <thead>
                    <tr>
                      <th>ប្រភេទ</th>
                      <th>ចំណងជើង</th>
                      <th>ខ្លឹមសារ</th>
                      <th>ថ្ងៃបង្ហោះ</th>
                      <th>លុប</th>
                    </tr>
                  </thead>
                  <tbody>
                    {announcements.map((item) => (
                      <tr key={item.id}>
                        <td>
                          <span className="badge badge-usd">{item.tag}</span>
                        </td>
                        <td style={{ fontWeight: 700 }}>{item.titleKm}</td>
                        <td style={{ maxWidth: 380, color: "#475569" }}>
                          {item.bodyKm}
                        </td>
                        <td style={{ fontSize: 12.5, color: "#64748b" }}>
                          {formatDate(item.createdAt)}
                        </td>
                        <td>
                          <button
                            className="btn btn-danger"
                            style={{ padding: "6px 10px" }}
                            onClick={() => handleDeleteAnnouncement(item.id)}
                          >
                            <Trash2 size={14} />
                          </button>
                        </td>
                      </tr>
                    ))}
                    {announcements.length === 0 && (
                      <tr>
                        <td
                          colSpan={5}
                          style={{
                            textAlign: "center",
                            padding: 24,
                            color: "#94a3b8",
                          }}
                        >
                          មិនទាន់មានសេចក្តីប្រកាសដែលបានបង្ហោះពី Web នៅឡើយទេ
                        </td>
                      </tr>
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          </>
        )}
      </main>

      {/* CUSTOMER DETAIL & SECURITY MODAL */}
      {selectedUser && (
        <div
          className="modal-backdrop"
          onClick={(e) => {
            if (e.target === e.currentTarget) setSelectedUserId(null);
          }}
        >
          <div className="modal-card">
            <div className="modal-header">
              <div>
                <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                  <h3 style={{ fontSize: 18, fontWeight: 800 }}>
                    {selectedUser.fullName || "អតិថិជន My Bank"}
                  </h3>
                  {selectedUser.role === "admin" && (
                    <span className="badge badge-admin">ADMIN</span>
                  )}
                </div>
                <span style={{ fontSize: 12.5, color: "#bae6fd" }}>
                  លេខទូរសព្ទ៖ {selectedUser.phone || "-"} • UID: {selectedUser.id}
                </span>
              </div>
              <button
                className="btn btn-outline"
                style={{ padding: "6px 10px" }}
                onClick={() => setSelectedUserId(null)}
              >
                <X size={16} />
              </button>
            </div>

            <div className="modal-body">
              <div className="detail-grid">
                <div className="detail-box">
                  <small>សមតុល្យ USD ({selectedUser.accountNumber || "-"})</small>
                  <strong style={{ color: "#15803d" }}>
                    ${Number(selectedUser.balance || 0).toFixed(2)}
                  </strong>
                </div>
                <div className="detail-box">
                  <small>សមតុល្យ KHR ({selectedUser.accountNumberKhr || "-"})</small>
                  <strong style={{ color: "#0369a1" }}>
                    {formatKhr(selectedUser.balanceKhr)}
                  </strong>
                </div>
                <div className="detail-box">
                  <small>កម្រិតផ្ទេរប្រចាំថ្ងៃ (Daily Limit)</small>
                  <strong>
                    {Number(selectedUser.dailyTransferLimitUsd || 0) > 0
                      ? `$${Number(selectedUser.dailyTransferLimitUsd).toFixed(0)} / ថ្ងៃ`
                      : "គ្មានកំណត់"}
                  </strong>
                </div>
                <div className="detail-box">
                  <small>ពិន្ទុ Rewards & កូដណែនាំ</small>
                  <strong style={{ display: "flex", alignItems: "center", gap: 4 }}>
                    <Award size={15} color="#7c3aed" />
                    {Number(selectedUser.rewardPoints || 0)} pts
                    {selectedUser.referralCode ? ` (${selectedUser.referralCode})` : ""}
                  </strong>
                </div>
              </div>

              <div className="security-box">
                <div
                  style={{
                    fontWeight: 700,
                    fontSize: 14,
                    color: "#92400e",
                    marginBottom: 10,
                  }}
                >
                  សកម្មភាពសុវត្ថិភាព និងជំនួយគណនី
                </div>
                <div style={{ display: "flex", flexWrap: "wrap", gap: 8, alignItems: "center" }}>
                  <button
                    type="button"
                    className="btn btn-warning"
                    onClick={() => handleResetPin(selectedUser)}
                  >
                    <KeyRound size={15} />
                    កំណត់លេខ PIN ឡើងវិញ (Reset PIN)
                  </button>

                  <button
                    type="button"
                    className={`btn ${selectedUser.virtualCardFrozen ? "btn-primary" : "btn-outline"
                      }`}
                    onClick={() => toggleFreezeCard(selectedUser)}
                  >
                    {selectedUser.virtualCardFrozen ? (
                      <>
                        <Unlock size={15} /> បើកកាតនិម្មិតឡើងវិញ
                      </>
                    ) : (
                      <>
                        <Snowflake size={15} /> បង្កកកាតនិម្មិត
                      </>
                    )}
                  </button>

                  {selectedUser.id !== user?.uid && (
                    <button
                      type="button"
                      className="btn btn-outline"
                      onClick={() => handleToggleAdminRole(selectedUser)}
                    >
                      <UserCheck size={15} />
                      {selectedUser.role === "admin"
                        ? "ដកសិទ្ធិ Admin"
                        : "តម្លើងជា Admin"}
                    </button>
                  )}

                  <span style={{ fontSize: 12, color: "#78350f", marginLeft: "auto" }}>
                    ស្ថានភាព PIN៖{" "}
                    <strong>
                      {(selectedUser.pin || "").length === 4
                        ? "បានកំណត់រួច"
                        : "មិនទាន់មាន PIN"}
                    </strong>
                  </span>
                </div>
              </div>

              <form className="withdraw-box" onSubmit={handleAdminWithdraw}>
                <div
                  style={{
                    fontWeight: 700,
                    fontSize: 14,
                    color: "#991b1b",
                    marginBottom: 10,
                  }}
                >
                  ដកប្រាក់ / កែតម្រូវសមតុល្យ (Admin Withdraw)
                </div>
                <div
                  style={{
                    display: "grid",
                    gridTemplateColumns: "repeat(auto-fit, minmax(150px, 1fr))",
                    gap: 10,
                    alignItems: "end",
                  }}
                >
                  <div>
                    <label className="label">រូបិយប័ណ្ណ</label>
                    <select
                      className="select"
                      value={withdrawCurrency}
                      onChange={(e) => setWithdrawCurrency(e.target.value)}
                    >
                      <option value="USD">USD ($)</option>
                      <option value="KHR">KHR (៛)</option>
                    </select>
                  </div>
                  <div>
                    <label className="label">ចំនួនទឹកប្រាក់ដក</label>
                    <input
                      className="input"
                      type="number"
                      step="any"
                      placeholder={withdrawCurrency === "USD" ? "10.00" : "40000"}
                      value={withdrawAmount}
                      onChange={(e) => setWithdrawAmount(e.target.value)}
                      required
                    />
                  </div>
                  <div>
                    <label className="label">មូលហេតុ / ចំណាំ</label>
                    <input
                      className="input"
                      placeholder="ឧ. កែតម្រូវប្រតិបត្តិការ"
                      value={withdrawNote}
                      onChange={(e) => setWithdrawNote(e.target.value)}
                    />
                  </div>
                  <button
                    type="submit"
                    className="btn btn-danger"
                    disabled={isWithdrawing}
                  >
                    <ArrowUpRight size={15} />
                    {isWithdrawing ? "កំពុងដក..." : "បញ្ជាក់ដកប្រាក់"}
                  </button>
                </div>
              </form>

              <div>
                <div
                  style={{
                    fontWeight: 700,
                    fontSize: 14.5,
                    marginBottom: 10,
                    display: "flex",
                    alignItems: "center",
                    gap: 6,
                  }}
                >
                  <Smartphone size={16} color="#005b96" />
                  ប្រវត្តិការចូលគណនី (Login History — 15 លើកចុងក្រោយ)
                </div>

                {loadingLogins ? (
                  <p style={{ color: "#64748b", fontSize: 13 }}>កំពុងទាញយកប្រវត្តិ...</p>
                ) : selectedUserLogins.length === 0 ? (
                  <div
                    style={{
                      padding: 16,
                      borderRadius: 12,
                      background: "#f8fafc",
                      color: "#64748b",
                      fontSize: 13,
                      textAlign: "center",
                    }}
                  >
                    មិនទាន់មានកំណត់ត្រា Login History សម្រាប់គណនីនេះទេ
                  </div>
                ) : (
                  <div className="login-list">
                    {selectedUserLogins.map((item, idx) => {
                      const actionText =
                        item.action === "password_changed"
                          ? "បានប្តូរពាក្យសម្ងាត់"
                          : item.action === "register"
                            ? "បង្កើតគណនីថ្មី"
                            : "ចូលគណនីជោគជ័យ";
                      return (
                        <div className="login-item" key={item.id}>
                          <div>
                            <div style={{ fontWeight: 700, color: "#0f172a" }}>
                              {item.deviceModel || "Unknown Device"}{" "}
                              {idx === 0 && (
                                <span
                                  className="badge badge-active"
                                  style={{ marginLeft: 6 }}
                                >
                                  ចុងក្រោយ
                                </span>
                              )}
                            </div>
                            <small style={{ color: "#64748b" }}>
                              {actionText}
                              {item.osVersion ? ` • ${item.osVersion}` : ""}
                            </small>
                          </div>
                          <div style={{ color: "#475569", fontSize: 12.5, fontWeight: 600 }}>
                            {formatDate(item.timestamp)}
                          </div>
                        </div>
                      );
                    })}
                  </div>
                )}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}