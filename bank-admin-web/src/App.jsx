import { useCallback, useEffect, useMemo, useState } from "react";
import { onAuthStateChanged, signInWithEmailAndPassword, signOut } from "firebase/auth";
import {
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  increment,
  limit,
  onSnapshot,
  orderBy,
  query,
  serverTimestamp,
  setDoc,
  updateDoc,
} from "firebase/firestore";
import {
  Activity,
  AlertTriangle,
  ArrowDownLeft,
  ArrowLeftRight,
  ArrowUpRight,
  Award,
  BadgeCheck,
  Ban,
  BellRing,
  Building2,
  CheckCircle2,
  ClipboardList,
  Clock,
  DollarSign,
  Download,
  Eye,
  KeyRound,
  Landmark,
  Lock,
  LogOut,
  Moon,
  PieChart,
  PiggyBank,
  PlusCircle,
  Printer,
  RefreshCw,
  Save,
  Scale,
  Search,
  Send,
  Settings,
  ShieldAlert,
  ShieldCheck,
  Smartphone,
  Snowflake,
  Sun,
  Trash2,
  TrendingUp,
  Unlock,
  Users,
  Wallet,
  Wifi,
  WifiOff,
  X,
} from "lucide-react";
import * as XLSX from "xlsx";
import { auth, db } from "./firebase";

const EMAIL_DOMAIN = "mybank.com";
const MYBANK_GATEWAY_BASE = "https://interbank-gateway.vercel.app";

const DEFAULT_BANK_CONFIG = {
  usdToKhrBuy: 4050,
  usdToKhrSell: 4100,
  fdRate3m: 4.5,
  fdRate6m: 5.5,
  fdRate12m: 7.5,
  defaultDailyLimitUsd: 5000,
  maintenanceMode: false,
};

const TX_TYPE_META = {
  transfer: { label: "ផ្ទេរប្រាក់ (Transfer)", color: "#0284c7" },
  transfer_out: { label: "ផ្ទេរឆ្លងធនាគារចេញ (Interbank Out)", color: "#0d9488" },
  transfer_in: { label: "ទទួលឆ្លងធនាគារចូល (Interbank In)", color: "#16a34a" },
  qr_payment: { label: "ទូទាត់ KHQR ឆ្លងធនាគារ", color: "#0891b2" },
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

const AUDIT_ACTION_META = {
  DEPOSIT: { label: "ដាក់ប្រាក់ (Deposit)", badgeClass: "badge-active" },
  WITHDRAW: { label: "ដកប្រាក់ (Withdraw)", badgeClass: "badge-khr" },
  FREEZE_CARD: { label: "បង្កកកាត (Freeze Card)", badgeClass: "badge-frozen" },
  UNFREEZE_CARD: { label: "បើកកាតវិញ (Unfreeze Card)", badgeClass: "badge-active" },
  SUSPEND_ACCOUNT: { label: "ផ្អាកគណនី (Suspend)", badgeClass: "badge-suspended" },
  UNSUSPEND_ACCOUNT: { label: "បើកគណនីវិញ (Unsuspend)", badgeClass: "badge-active" },
  VERIFY_KYC: { label: "បញ្ជាក់ KYC Verified", badgeClass: "badge-kyc" },
  REVOKE_KYC: { label: "ដកស្លាក KYC", badgeClass: "badge-frozen" },
  UPDATE_DAILY_LIMIT: { label: "កែកម្រិតផ្ទេរប្រចាំថ្ងៃ", badgeClass: "badge-usd" },
  RESET_PIN: { label: "កំណត់ PIN ថ្មី (Reset PIN)", badgeClass: "badge-frozen" },
  PROMOTE_ADMIN: { label: "តម្លើងជា Admin", badgeClass: "badge-admin" },
  DEMOTE_ADMIN: { label: "ដកសិទ្ធិ Admin", badgeClass: "badge-khr" },
  PUBLISH_ANNOUNCEMENT: { label: "បង្ហោះសេចក្តីប្រកាស", badgeClass: "badge-usd" },
  DELETE_ANNOUNCEMENT: { label: "លុបសេចក្តីប្រកាស", badgeClass: "badge-khr" },
  UPDATE_SETTINGS: { label: "កែការកំណត់ធនាគារ", badgeClass: "badge-admin" },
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

function formatIsoDate(isoStr) {
  if (!isoStr) return "-";
  const d = new Date(isoStr);
  if (isNaN(d.getTime())) return "-";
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

  // Dark Mode state (persisted in localStorage)
  const [darkMode, setDarkMode] = useState(() => {
    try {
      return localStorage.getItem("mybank_admin_theme") === "dark";
    } catch {
      return false;
    }
  });

  // Login form state
  const [phoneInput, setPhoneInput] = useState("");
  const [passwordInput, setPasswordInput] = useState("");
  const [loginError, setLoginError] = useState("");
  const [isLoggingIn, setIsLoggingIn] = useState(false);

  // Active Tab: analytics | transactions | interbank | deposits | users | announcements | audit | settings
  const [activeTab, setActiveTab] = useState("analytics");
  const [usersList, setUsersList] = useState([]);
  const [transactions, setTransactions] = useState([]);
  const [announcements, setAnnouncements] = useState([]);
  const [auditLogs, setAuditLogs] = useState([]);
  const [banksList, setBanksList] = useState([]);

  // Gateway Health & Partner Bank Form state
  const [gatewayHealth, setGatewayHealth] = useState({
    status: "unknown", // unknown | checking | online | offline
    latencyMs: null,
    checkedAt: null,
    error: "",
  });
  const [showAddBankForm, setShowAddBankForm] = useState(false);
  const [bankFormCode, setBankFormCode] = useState("");
  const [bankFormNameEn, setBankFormNameEn] = useState("");
  const [bankFormNameKh, setBankFormNameKh] = useState("");
  const [bankFormKhqrGui, setBankFormKhqrGui] = useState("");
  const [bankFormGatewayUrl, setBankFormGatewayUrl] = useState("");
  const [isSavingBank, setIsSavingBank] = useState(false);

  // Fixed Deposits Portfolio state
  const [fixedDeposits, setFixedDeposits] = useState([]);
  const [loadingDeposits, setLoadingDeposits] = useState(false);

  // Bank Settings (Firestore: settings/bank_config)
  const [bankConfig, setBankConfig] = useState(DEFAULT_BANK_CONFIG);
  const [configMeta, setConfigMeta] = useState({ updatedAt: null, updatedBy: "" });
  const [isSavingConfig, setIsSavingConfig] = useState(false);

  // Inter-Bank Clearing (Firestore real-time) state
  const [interbankDirFilter, setInterbankDirFilter] = useState("ALL");
  const [interbankStatusFilter, setInterbankStatusFilter] = useState("ALL");
  const [interbankSearch, setInterbankSearch] = useState("");
  const [lastInterbankSync, setLastInterbankSync] = useState(null);

  // Filters & Search
  const [userSearch, setUserSearch] = useState("");
  const [userStatusFilter, setUserStatusFilter] = useState("ALL"); // ALL | UNVERIFIED | VERIFIED | FROZEN | SUSPENDED
  const [txCurrencyFilter, setTxCurrencyFilter] = useState("ALL");
  const [txTypeFilter, setTxTypeFilter] = useState("ALL");
  const [txDateFrom, setTxDateFrom] = useState("");
  const [txDateTo, setTxDateTo] = useState("");
  const [txSearch, setTxSearch] = useState("");
  const [auditActionFilter, setAuditActionFilter] = useState("ALL");
  const [auditSearch, setAuditSearch] = useState("");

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
  const [dailyLimitInput, setDailyLimitInput] = useState("");
  const [isSavingLimit, setIsSavingLimit] = useState(false);

  // Announcement form state
  const [tag, setTag] = useState("សេចក្តីប្រកាស");
  const [titleKm, setTitleKm] = useState("");
  const [titleEn, setTitleEn] = useState("");
  const [bodyKm, setBodyKm] = useState("");
  const [bodyEn, setBodyEn] = useState("");
  const [isPublishing, setIsPublishing] = useState(false);
  const [statusBanner, setStatusBanner] = useState("");
  const [dialogState, setDialogState] = useState(null);
  const [isDialogBusy, setIsDialogBusy] = useState(false);

  function showNoticeDialog(message, title = "ការជូនដំណឹង") {
    setDialogState({
      mode: "alert",
      title,
      message,
      tone: "warning",
      confirmLabel: "យល់ព្រម",
    });
  }

  function showConfirmDialog({
    title,
    message,
    tone = "danger",
    confirmLabel = "បញ្ជាក់",
    onConfirm,
  }) {
    setDialogState({
      mode: "confirm",
      title,
      message,
      tone,
      confirmLabel,
      onConfirm,
    });
  }

  // Sync Dark Mode class to document.body
  useEffect(() => {
    document.body.classList.toggle("dark-mode", darkMode);
    try {
      localStorage.setItem("mybank_admin_theme", darkMode ? "dark" : "light");
    } catch {
      // ignore storage error
    }
  }, [darkMode]);

  // Admin Audit Log Helper
  async function logAdminAction({
    action,
    targetName,
    targetUid = "",
    details = "",
  }) {
    if (!user) return;
    try {
      await addDoc(collection(db, "admin_logs"), {
        adminUid: user.uid,
        adminName: adminProfile?.fullName || user.email || "Admin",
        adminEmail: user.email || "",
        action,
        targetName: targetName || "-",
        targetUid,
        details,
        timestamp: serverTimestamp(),
      });
    } catch (err) {
      console.warn("Failed to write admin_logs:", err);
    }
  }

  // Refresh timestamp for Inter-Bank Hub (data streams live from Firestore)
  const fetchInterbankClearing = useCallback(() => {
    setLastInterbankSync(new Date());
  }, []);

  // Ping MYBANK live interbank gateway health
  const checkGatewayHealth = useCallback(async () => {
    setGatewayHealth((prev) => ({ ...prev, status: "checking", error: "" }));
    const started = performance.now();
    try {
      const res = await fetch(`${MYBANK_GATEWAY_BASE}/health`);
      const latencyMs = Math.round(performance.now() - started);
      if (!res.ok) throw new Error(`HTTP ${res.status}`);
      await res.json();
      setGatewayHealth({
        status: "online",
        latencyMs,
        checkedAt: new Date(),
        error: "",
      });
    } catch (err) {
      setGatewayHealth({
        status: "offline",
        latencyMs: null,
        checkedAt: new Date(),
        error: err?.message || "Unreachable",
      });
    }
  }, []);

  // Load Fixed Deposits across all users
  const loadFixedDeposits = useCallback(async (usersSnapshotList) => {
    const sourceUsers = Array.isArray(usersSnapshotList) ? usersSnapshotList : [];
    if (sourceUsers.length === 0) {
      setFixedDeposits([]);
      return;
    }
    setLoadingDeposits(true);
    try {
      const results = await Promise.all(
        sourceUsers.map(async (u) => {
          try {
            const fdSnap = await getDocs(
              collection(db, "users", u.id, "fixed_deposits")
            );
            return fdSnap.docs.map((d) => ({
              id: d.id,
              userId: u.id,
              ownerName: u.fullName || u.phone || u.id,
              accountNumber: u.accountNumber || "-",
              userRef: u,
              ...d.data(),
            }));
          } catch {
            return [];
          }
        })
      );
      const flat = results.flat().sort((a, b) => {
        const ta = a.createdAt?.toMillis ? a.createdAt.toMillis() : 0;
        const tb = b.createdAt?.toMillis ? b.createdAt.toMillis() : 0;
        return tb - ta;
      });
      setFixedDeposits(flat);
    } finally {
      setLoadingDeposits(false);
    }
  }, []);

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

  // Load real-time Firestore collections when authenticated as admin
  useEffect(() => {
    if (!user) return;

    const unsubUsers = onSnapshot(collection(db, "users"), (snap) => {
      setUsersList(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
    });

    const txQuery = query(
      collection(db, "transactions"),
      orderBy("timestamp", "desc"),
      limit(300)
    );
    const unsubTx = onSnapshot(txQuery, (snap) => {
      setTransactions(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
      setLastInterbankSync(new Date());
    });

    const annQuery = query(
      collection(db, "announcements"),
      orderBy("createdAt", "desc"),
      limit(30)
    );
    const unsubAnn = onSnapshot(annQuery, (snap) => {
      setAnnouncements(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
    });

    const auditQuery = query(
      collection(db, "admin_logs"),
      orderBy("timestamp", "desc"),
      limit(150)
    );
    const unsubAudit = onSnapshot(
      auditQuery,
      (snap) => {
        setAuditLogs(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
      },
      () => {
        setAuditLogs([]);
      }
    );

    const unsubSettings = onSnapshot(
      doc(db, "settings", "bank_config"),
      (snap) => {
        if (snap.exists()) {
          const data = snap.data();
          setBankConfig({
            usdToKhrBuy: Number(data.usdToKhrBuy ?? DEFAULT_BANK_CONFIG.usdToKhrBuy),
            usdToKhrSell: Number(data.usdToKhrSell ?? DEFAULT_BANK_CONFIG.usdToKhrSell),
            fdRate3m: Number(data.fdRate3m ?? DEFAULT_BANK_CONFIG.fdRate3m),
            fdRate6m: Number(data.fdRate6m ?? DEFAULT_BANK_CONFIG.fdRate6m),
            fdRate12m: Number(data.fdRate12m ?? DEFAULT_BANK_CONFIG.fdRate12m),
            defaultDailyLimitUsd: Number(
              data.defaultDailyLimitUsd ?? DEFAULT_BANK_CONFIG.defaultDailyLimitUsd
            ),
            maintenanceMode: Boolean(data.maintenanceMode),
          });
          setConfigMeta({
            updatedAt: data.updatedAt || null,
            updatedBy: data.updatedBy || "",
          });
        }
      },
      () => {
        // fallback to default config if rules block
      }
    );

    const unsubBanks = onSnapshot(
      collection(db, "banks"),
      (snap) => {
        setBanksList(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
      },
      () => {
        setBanksList([]);
      }
    );

    return () => {
      unsubUsers();
      unsubTx();
      unsubAnn();
      unsubAudit();
      unsubSettings();
      unsubBanks();
    };
  }, [user]);

  useEffect(() => {
    if (!user) return;
    checkGatewayHealth();
  }, [user, checkGatewayHealth]);

  useEffect(() => {
    if (!user || activeTab !== "deposits") return;
    loadFixedDeposits(usersList);
  }, [user, activeTab, usersList, loadFixedDeposits]);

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

  function openCustomerDetail(u) {
    setSelectedUserId(u.id);
    setWithdrawCurrency("USD");
    setWithdrawAmount("");
    setWithdrawNote("");
    setDailyLimitInput(
      u.dailyTransferLimitUsd !== undefined && u.dailyTransferLimitUsd !== null
        ? String(u.dailyTransferLimitUsd)
        : "0"
    );
  }

  const stats = useMemo(() => {
    let totalUsd = 0;
    let totalKhr = 0;
    let frozenCards = 0;
    let suspendedUsers = 0;
    let kycCount = 0;
    let customerCount = 0;
    let adminCount = 0;
    for (const u of usersList) {
      const isAdmin = String(u.role || "").toLowerCase() === "admin";
      if (isAdmin) {
        adminCount++;
        continue;
      }
      customerCount++;
      totalUsd += Number(u.balance || 0);
      totalKhr += Number(u.balanceKhr || 0);
      if (u.virtualCardFrozen) frozenCards++;
      if (u.isSuspended) suspendedUsers++;
      if (u.kycVerified) kycCount++;
    }
    return {
      totalUsers: customerCount,
      adminCount,
      totalUsd,
      totalKhr,
      frozenCards,
      suspendedUsers,
      kycCount,
      totalTx: transactions.length,
    };
  }, [usersList, transactions]);

  // Derive Inter-Bank transactions from real-time Firestore `transactions`
  const interbankList = useMemo(() => {
    return transactions
      .filter((tx) => {
        const dir = String(tx.direction || "").toLowerCase();
        const type = String(tx.type || "").toLowerCase();
        const fromBank = String(tx.fromBankCode || "").toUpperCase();
        const toBank = String(tx.toBankCode || "").toUpperCase();
        const senderId = String(tx.senderId || "");
        const receiverId = String(tx.receiverId || "");
        return (
          dir === "interbank" ||
          type === "transfer_in" ||
          type === "transfer_out" ||
          type === "qr_payment" ||
          (fromBank && fromBank !== "MYBANK") ||
          (toBank && toBank !== "MYBANK") ||
          senderId === "FRIENDBANK" ||
          senderId === "DEMOBANK" ||
          receiverId.startsWith("FRIENDBANK:") ||
          receiverId.startsWith("DEMOBANK:")
        );
      })
      .map((tx) => {
        const type = String(tx.type || "").toLowerCase();
        const receiverId = String(tx.receiverId || "");
        const senderId = String(tx.senderId || "");
        const isInbound =
          type === "transfer_in" ||
          senderId === "FRIENDBANK" ||
          senderId === "DEMOBANK" ||
          (tx.fromBankCode && String(tx.fromBankCode).toUpperCase() !== "MYBANK");

        const fromBank = String(
          tx.fromBankCode ||
          (isInbound
            ? senderId === "FRIENDBANK"
              ? "FRIENDBANK"
              : "DEMOBANK"
            : "MYBANK")
        ).toUpperCase();

        const toBank = String(
          tx.toBankCode ||
          (!isInbound
            ? receiverId.includes(":")
              ? receiverId.split(":")[0]
              : "DEMOBANK"
            : "MYBANK")
        ).toUpperCase();

        const rawAmount =
          typeof tx.amount === "number"
            ? tx.amount
            : Number(tx.amountMinor || 0) / 100;

        const rawStatus = String(tx.status || "success").toUpperCase();
        const ts = tx.timestamp || tx.createdAt;
        const createdIso =
          ts && typeof ts.toDate === "function"
            ? ts.toDate().toISOString()
            : typeof ts === "string"
              ? ts
              : "";

        return {
          id: tx.id,
          tx_ref: tx.reference || tx.id.slice(0, 12).toUpperCase(),
          from_bank: fromBank,
          to_bank: toBank,
          sender_name:
            tx.senderName ||
            (isInbound ? tx.counterpartyName : "My Bank Customer") ||
            "-",
          sender_account:
            tx.senderAccount || (isInbound ? tx.counterpartyAccount : "") || "-",
          to_account:
            tx.receiverAccount || (!isInbound ? tx.counterpartyAccount : "") || "-",
          to_name:
            tx.receiverName || (!isInbound ? tx.counterpartyName : "") || "",
          amount: rawAmount,
          currency: String(tx.currency || "USD").toUpperCase(),
          status: rawStatus === "COMPLETED" ? "SUCCESS" : rawStatus,
          note: tx.note || "",
          created_at: createdIso,
        };
      });
  }, [transactions]);

  // Inter-Bank Settlement Statistics (MYBANK <-> DEMOBANK)
  const interbankStats = useMemo(() => {
    let outUsd = 0;
    let outKhr = 0;
    let outCount = 0;
    let inUsd = 0;
    let inKhr = 0;
    let inCount = 0;
    let pendingCount = 0;

    for (const item of interbankList) {
      const fromBank = String(item.from_bank || "").toUpperCase();
      const toBank = String(item.to_bank || "").toUpperCase();
      const cur = String(item.currency || "USD").toUpperCase();
      const amt = Number(item.amount || 0);
      const status = String(item.status || "SUCCESS").toUpperCase();

      if (status === "PENDING") pendingCount += 1;
      if (status === "FAILED") continue;

      if (fromBank === "MYBANK") {
        outCount += 1;
        if (cur === "KHR") outKhr += amt;
        else outUsd += amt;
      } else if (toBank === "MYBANK") {
        inCount += 1;
        if (cur === "KHR") inKhr += amt;
        else inUsd += amt;
      }
    }

    return {
      total: interbankList.length,
      outUsd,
      outKhr,
      outCount,
      inUsd,
      inKhr,
      inCount,
      netUsd: inUsd - outUsd,
      netKhr: inKhr - outKhr,
      pendingCount,
    };
  }, [interbankList]);

  const filteredInterbank = useMemo(() => {
    const q = interbankSearch.trim().toLowerCase();
    return interbankList.filter((item) => {
      const fromBank = String(item.from_bank || "").toUpperCase();
      const toBank = String(item.to_bank || "").toUpperCase();
      const status = String(item.status || "SUCCESS").toUpperCase();

      if (interbankDirFilter === "OUT" && fromBank !== "MYBANK") return false;
      if (interbankDirFilter === "IN" && toBank !== "MYBANK") return false;
      if (interbankStatusFilter !== "ALL" && status !== interbankStatusFilter) {
        return false;
      }

      if (!q) return true;
      return [
        item.tx_ref,
        item.from_bank,
        item.to_bank,
        item.sender_name,
        item.sender_account,
        item.to_name,
        item.to_account,
        item.note,
      ].some((v) => String(v || "").toLowerCase().includes(q));
    });
  }, [interbankList, interbankDirFilter, interbankStatusFilter, interbankSearch]);

  const filteredAuditLogs = useMemo(() => {
    const q = auditSearch.trim().toLowerCase();
    return auditLogs.filter((log) => {
      if (auditActionFilter !== "ALL" && log.action !== auditActionFilter) {
        return false;
      }
      if (!q) return true;
      return [
        log.adminName,
        log.adminEmail,
        log.action,
        log.targetName,
        log.details,
      ].some((v) => String(v || "").toLowerCase().includes(q));
    });
  }, [auditLogs, auditActionFilter, auditSearch]);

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

  // Distinct transaction types for dropdown filter
  const availableTxTypes = useMemo(() => {
    const types = new Set(Object.keys(TX_TYPE_META));
    for (const tx of transactions) {
      if (tx.type) types.add(String(tx.type).toLowerCase());
    }
    return Array.from(types);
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

  const adminUsers = useMemo(
    () => filteredUsers.filter((u) => String(u.role || "").toLowerCase() === "admin"),
    [filteredUsers]
  );

  const userFilterCounts = useMemo(() => {
    const customers = filteredUsers.filter(
      (u) => String(u.role || "").toLowerCase() !== "admin"
    );
    return {
      all: customers.length,
      unverified: customers.filter((u) => !u.kycVerified).length,
      verified: customers.filter((u) => Boolean(u.kycVerified)).length,
      frozen: customers.filter((u) => Boolean(u.virtualCardFrozen)).length,
      suspended: customers.filter((u) => Boolean(u.isSuspended)).length,
    };
  }, [filteredUsers]);

  const customerUsers = useMemo(() => {
    const base = filteredUsers.filter(
      (u) => String(u.role || "").toLowerCase() !== "admin"
    );
    if (userStatusFilter === "UNVERIFIED") return base.filter((u) => !u.kycVerified);
    if (userStatusFilter === "VERIFIED") return base.filter((u) => Boolean(u.kycVerified));
    if (userStatusFilter === "FROZEN") return base.filter((u) => Boolean(u.virtualCardFrozen));
    if (userStatusFilter === "SUSPENDED") return base.filter((u) => Boolean(u.isSuspended));
    return base;
  }, [filteredUsers, userStatusFilter]);

  const riskSummary = useMemo(() => {
    const highValueTxs = transactions.filter((tx) => {
      const cur = String(tx.currency || "USD").toUpperCase();
      const amt =
        typeof tx.amount === "number"
          ? tx.amount
          : Number(tx.amountMinor || 0) / 100;
      return (cur === "USD" && amt >= 500) || (cur === "KHR" && amt >= 2000000);
    });
    const failedInterbankTxs = interbankList.filter(
      (tx) => String(tx.status || "").toUpperCase() === "FAILED"
    );
    const suspendedAccounts = usersList.filter((u) => Boolean(u.isSuspended));
    const frozenCardAccounts = usersList.filter((u) => Boolean(u.virtualCardFrozen));
    return {
      highValueTxs,
      failedInterbankTxs,
      suspendedAccounts,
      frozenCardAccounts,
      totalFlags:
        highValueTxs.length +
        failedInterbankTxs.length +
        suspendedAccounts.length,
    };
  }, [transactions, interbankList, usersList]);

  const topCustomers = useMemo(() => {
    const txCountByUid = {};
    for (const tx of transactions) {
      const uids = Array.isArray(tx.participants) ? tx.participants : [];
      for (const uid of uids) {
        txCountByUid[uid] = (txCountByUid[uid] || 0) + 1;
      }
    }
    return usersList
      .filter((u) => String(u.role || "").toLowerCase() !== "admin")
      .map((u) => ({
        ...u,
        txCount: txCountByUid[u.id] || 0,
      }))
      .sort((a, b) => Number(b.balance || 0) - Number(a.balance || 0))
      .slice(0, 5);
  }, [usersList, transactions]);

  const fixedDepositStats = useMemo(() => {
    let activePrincipal = 0;
    let expectedInterest = 0;
    let activeCount = 0;
    let closedCount = 0;
    for (const fd of fixedDeposits) {
      if (String(fd.status || "active") === "active") {
        activeCount++;
        activePrincipal += Number(fd.principal || 0);
        expectedInterest += Number(fd.expectedInterest || 0);
      } else {
        closedCount++;
      }
    }
    return { activePrincipal, expectedInterest, activeCount, closedCount };
  }, [fixedDeposits]);

  // Filtered Transactions (Currency + Type + Date Range + Search)
  const filteredTransactions = useMemo(() => {
    const q = txSearch.trim().toLowerCase();
    const fromDate = txDateFrom ? new Date(`${txDateFrom}T00:00:00`) : null;
    const toDate = txDateTo ? new Date(`${txDateTo}T23:59:59.999`) : null;

    return transactions.filter((tx) => {
      if (txCurrencyFilter !== "ALL") {
        const cur = String(tx.currency || "USD").toUpperCase();
        const fromCur = String(tx.fromCurrency || "").toUpperCase();
        const toCur = String(tx.toCurrency || "").toUpperCase();
        if (
          cur !== txCurrencyFilter &&
          fromCur !== txCurrencyFilter &&
          toCur !== txCurrencyFilter
        ) {
          return false;
        }
      }

      if (txTypeFilter !== "ALL") {
        const typeStr = String(tx.type || "transfer").toLowerCase();
        if (typeStr !== txTypeFilter) return false;
      }

      if (fromDate || toDate) {
        const txDt = tx.timestamp && tx.timestamp.toDate ? tx.timestamp.toDate() : null;
        if (!txDt) return false;
        if (fromDate && txDt < fromDate) return false;
        if (toDate && txDt > toDate) return false;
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
  }, [transactions, txCurrencyFilter, txTypeFilter, txDateFrom, txDateTo, txSearch]);

  const hasActiveTxFilters =
    txCurrencyFilter !== "ALL" ||
    txTypeFilter !== "ALL" ||
    txDateFrom !== "" ||
    txDateTo !== "" ||
    txSearch.trim() !== "";

  function resetTxFilters() {
    setTxCurrencyFilter("ALL");
    setTxTypeFilter("ALL");
    setTxDateFrom("");
    setTxDateTo("");
    setTxSearch("");
  }

  // Export Transactions as Excel (.xlsx)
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

    const dateTag =
      txDateFrom || txDateTo
        ? `${txDateFrom || "start"}_to_${txDateTo || "now"}`
        : new Date().toISOString().slice(0, 10);
    downloadExcel(
      `mybank-transactions-${dateTag}.xlsx`,
      "Transactions",
      headers,
      rows,
      colWidths
    );
    setStatusBanner(`បានទាញយកឯកសារ Excel ប្រតិបត្តិការចំនួន ${rows.length} ជួររួចរាល់!`);
  }

  // Export Inter-Bank Clearing as Excel (.xlsx)
  function handleExportInterbankExcel() {
    const headers = [
      "ល.រ (No.)",
      "លេខយោង (Tx Ref)",
      "ទិសដៅ (Direction)",
      "ពីធនាគារ (From Bank)",
      "ទៅធនាគារ (To Bank)",
      "អ្នកផ្ញើ (Sender Name)",
      "គណនីអ្នកផ្ញើ (Sender Account)",
      "គណនីអ្នកទទួល (To Account)",
      "ទឹកប្រាក់ (Amount)",
      "រូបិយប័ណ្ណ (Currency)",
      "ស្ថានភាព (Status)",
      "កំណត់ចំណាំ (Note)",
      "កាលបរិច្ឆេទ (Created At)",
    ];
    const colWidths = [8, 24, 18, 14, 14, 22, 18, 18, 15, 12, 14, 30, 20];

    const rows = filteredInterbank.map((item, idx) => {
      const fromBank = String(item.from_bank || "").toUpperCase();
      const dir = fromBank === "MYBANK" ? "Outgoing (ចេញ)" : "Incoming (ចូល)";
      return [
        idx + 1,
        String(item.tx_ref || "-"),
        dir,
        fromBank,
        String(item.to_bank || "").toUpperCase(),
        String(item.sender_name || "-"),
        String(item.sender_account || "-"),
        String(item.to_account || "-"),
        Number(item.amount || 0),
        String(item.currency || "USD").toUpperCase(),
        String(item.status || "PENDING").toUpperCase(),
        String(item.note || ""),
        formatIsoDate(item.created_at),
      ];
    });

    const today = new Date().toISOString().slice(0, 10);
    downloadExcel(
      `mybank-interbank-clearing-${today}.xlsx`,
      "InterBankClearing",
      headers,
      rows,
      colWidths
    );
    setStatusBanner(`បានទាញយកឯកសារ Excel ប្រតិបត្តិការឆ្លងធនាគារចំនួន ${rows.length} ជួររួចរាល់!`);
  }

  function escapeHtml(raw) {
    return String(raw || "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;");
  }

  function handlePrintInterbankPdf() {
    const win = window.open("", "_blank", "width=960,height=720");
    if (!win) {
      showNoticeDialog("សូមអនុញ្ញាត Pop-up ក្នុង Browser ដើម្បីបោះពុម្ពរបាយការណ៍ PDF");
      return;
    }
    const nowStr = new Date().toLocaleString("en-GB");
    const rowsHtml = filteredInterbank
      .map((item, idx) => {
        const isOut = String(item.from_bank || "").toUpperCase() === "MYBANK";
        const isKhr = String(item.currency || "USD").toUpperCase() === "KHR";
        const amtText = isKhr
          ? formatKhr(item.amount)
          : `$${Number(item.amount || 0).toFixed(2)}`;
        return `<tr>
          <td>${idx + 1}</td>
          <td>${escapeHtml(item.tx_ref)}</td>
          <td>${escapeHtml(item.from_bank)} → ${escapeHtml(item.to_bank)}</td>
          <td>${escapeHtml(item.sender_name)} (${escapeHtml(item.sender_account)})</td>
          <td>${escapeHtml(item.to_name || "-")} (${escapeHtml(item.to_account)})</td>
          <td style="font-weight:700;color:${isOut ? "#dc2626" : "#16a34a"}">${isOut ? "-" : "+"}${escapeHtml(amtText)}</td>
          <td>${escapeHtml(item.status)}</td>
          <td>${escapeHtml(formatIsoDate(item.created_at))}</td>
        </tr>`;
      })
      .join("");

    win.document.write(`<!doctype html>
<html>
<head>
  <meta charset="utf-8" />
  <title>MYBANK Interbank Settlement Report</title>
  <style>
    body { font-family: Arial, sans-serif; padding: 28px; color: #0f172a; }
    h1 { margin: 0 0 4px; color: #002e5d; font-size: 20px; }
    .sub { color: #64748b; font-size: 12px; margin-bottom: 18px; }
    .kpis { display: flex; gap: 12px; margin-bottom: 18px; }
    .kpi { flex: 1; border: 1px solid #cbd5e1; border-radius: 8px; padding: 10px 12px; }
    .kpi .lbl { font-size: 11px; color: #64748b; }
    .kpi .val { font-size: 16px; font-weight: 700; margin-top: 2px; }
    table { width: 100%; border-collapse: collapse; font-size: 12px; }
    th, td { border: 1px solid #e2e8f0; padding: 7px 8px; text-align: left; }
    th { background: #f1f5f9; }
    @media print { body { padding: 10px; } }
  </style>
</head>
<body>
  <h1>MY BANK — INTERBANK SETTLEMENT REPORT</h1>
  <div class="sub">Generated: ${escapeHtml(nowStr)} • Filter: ${escapeHtml(interbankDirFilter)} / ${escapeHtml(interbankStatusFilter)}</div>
  <div class="kpis">
    <div class="kpi"><div class="lbl">Outgoing (MYBANK → Partner)</div><div class="val">$${interbankStats.outUsd.toFixed(2)}${interbankStats.outKhr > 0 ? ` + ${escapeHtml(formatKhr(interbankStats.outKhr))}` : ""} (${interbankStats.outCount})</div></div>
    <div class="kpi"><div class="lbl">Incoming (Partner → MYBANK)</div><div class="val">$${interbankStats.inUsd.toFixed(2)}${interbankStats.inKhr > 0 ? ` + ${escapeHtml(formatKhr(interbankStats.inKhr))}` : ""} (${interbankStats.inCount})</div></div>
    <div class="kpi"><div class="lbl">Net Settlement (MYBANK)</div><div class="val">${interbankStats.netUsd >= 0 ? "+" : "-"}$${Math.abs(interbankStats.netUsd).toFixed(2)}</div></div>
  </div>
  <table>
    <thead><tr><th>#</th><th>Reference</th><th>Route</th><th>Sender</th><th>Receiver</th><th>Amount</th><th>Status</th><th>Date</th></tr></thead>
    <tbody>${rowsHtml || '<tr><td colspan="8" style="text-align:center">No transactions</td></tr>'}</tbody>
  </table>
  <script>window.onload = () => window.print();</script>
</body>
</html>`);
    win.document.close();
  }

  async function handleToggleBankActive(bank) {
    const nextActive = bank.isActive === false;
    try {
      await setDoc(
        doc(db, "banks", bank.code || bank.id),
        { isActive: nextActive, updatedAt: serverTimestamp() },
        { merge: true }
      );
      await logAdminAction({
        action: nextActive ? "ENABLE_PARTNER_BANK" : "DISABLE_PARTNER_BANK",
        targetName: bank.code || bank.id,
        details: nextActive ? "បើកដំណើរការធនាគារដៃគូ" : "បិទធនាគារដៃគូបណ្តោះអាសន្ន",
      });
      setStatusBanner(
        `${bank.code || bank.id}: ${nextActive ? "បានបើកដំណើរការ" : "បានបិទបណ្តោះអាសន្ន"}`
      );
    } catch (err) {
      showNoticeDialog("មិនអាចកែប្រែស្ថានភាពធនាគារដៃគូបានទេ៖ " + err.message);
    }
  }

  async function handleSavePartnerBank(e) {
    e.preventDefault();
    const code = bankFormCode.trim().toUpperCase().replace(/[^A-Z0-9]/g, "");
    if (code.length < 3 || code.length > 12) {
      showNoticeDialog("កូដធនាគារត្រូវមាន 3–12 តួអក្សរ (អក្សរធំ/លេខ)");
      return;
    }
    setIsSavingBank(true);
    try {
      await setDoc(
        doc(db, "banks", code),
        {
          code,
          nameEn: bankFormNameEn.trim() || code,
          nameKh: bankFormNameKh.trim() || bankFormNameEn.trim() || code,
          khqrGui: (bankFormKhqrGui.trim() || `${code.toLowerCase()}@khqr`).toLowerCase(),
          gatewayUrl: bankFormGatewayUrl.trim(),
          isActive: true,
          updatedAt: serverTimestamp(),
        },
        { merge: true }
      );
      await logAdminAction({
        action: "UPSERT_PARTNER_BANK",
        targetName: code,
        details: `GUI=${bankFormKhqrGui.trim() || `${code.toLowerCase()}@khqr`}`,
      });
      setBankFormCode("");
      setBankFormNameEn("");
      setBankFormNameKh("");
      setBankFormKhqrGui("");
      setBankFormGatewayUrl("");
      setShowAddBankForm(false);
      setStatusBanner(`បានរក្សាទុកធនាគារដៃគូ ${code} ចូល Firestore រួចរាល់!`);
    } catch (err) {
      showNoticeDialog("មិនអាចរក្សាទុកធនាគារដៃគូបានទេ៖ " + err.message);
    } finally {
      setIsSavingBank(false);
    }
  }

  // Export Customers as Excel (.xlsx)
  function handleExportUsersExcel() {
    const headers = [
      "ល.រ (No.)",
      "ឈ្មោះអតិថិជន (Full Name)",
      "លេខទូរសព្ទ (Phone)",
      "តួនាទី (Role)",
      "ស្ថានភាពគណនី (Account Status)",
      "ផ្ទៀងផ្ទាត់អត្តសញ្ញាណ (KYC)",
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
    const colWidths = [8, 22, 16, 12, 18, 16, 16, 16, 16, 18, 16, 18, 14, 18, 30];

    const rows = filteredUsers.map((u, idx) => [
      idx + 1,
      String(u.fullName || "-"),
      String(u.phone || "-"),
      String(u.role || "user").toUpperCase(),
      u.isSuspended ? "Suspended (បានផ្អាក)" : "Active (ដំណើរការ)",
      u.kycVerified ? "Verified (បានបញ្ជាក់)" : "Unverified",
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

  // Export Admin Audit Logs as Excel (.xlsx)
  function handleExportAuditLogsExcel() {
    const headers = [
      "ល.រ (No.)",
      "អ្នកគ្រប់គ្រង (Admin Name)",
      "អ៊ីមែល (Admin Email)",
      "សកម្មភាព (Action)",
      "អតិថិជន / គោលដៅ (Target)",
      "ព័ត៌មានលម្អិត (Details)",
      "កាលបរិច្ឆេទ (Date & Time)",
    ];
    const colWidths = [8, 20, 24, 22, 22, 42, 20];

    const rows = filteredAuditLogs.map((log, idx) => [
      idx + 1,
      String(log.adminName || "-"),
      String(log.adminEmail || "-"),
      AUDIT_ACTION_META[log.action]?.label || String(log.action || "-"),
      String(log.targetName || "-"),
      String(log.details || ""),
      formatDate(log.timestamp),
    ]);

    const today = new Date().toISOString().slice(0, 10);
    downloadExcel(
      `mybank-admin-audit-logs-${today}.xlsx`,
      "AdminAuditLogs",
      headers,
      rows,
      colWidths
    );
    setStatusBanner(`បានទាញយកឯកសារ Excel កំណត់ត្រា Admin ចំនួន ${rows.length} ជួររួចរាល់!`);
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
    await logAdminAction({
      action: nextState ? "FREEZE_CARD" : "UNFREEZE_CARD",
      targetName: targetUser.fullName || targetUser.phone || targetUser.id,
      targetUid: targetUser.id,
      details: nextState
        ? `បង្កកកាតនិម្មិតរបស់គណនី ${targetUser.accountNumber || ""}`
        : `បើកដំណើរការកាតនិម្មិតឡើងវិញ (${targetUser.accountNumber || ""})`,
    });
    setStatusBanner(
      nextState
        ? `បានបង្កកកាតនិម្មិតរបស់ ${targetUser.fullName}`
        : `បានបើកដំណើរការកាតរបស់ ${targetUser.fullName} ឡើងវិញ`
    );
  }

  function handleToggleSuspendAccount(targetUser) {
    if (targetUser.id === user?.uid || String(targetUser.role || "").toLowerCase() === "admin") {
      showNoticeDialog("មិនអាចផ្អាកគណនី Admin បានទេ!");
      return;
    }
    const nextState = !targetUser.isSuspended;
    showConfirmDialog({
      title: nextState ? "បញ្ជាក់ការផ្អាកគណនី" : "បើកដំណើរការគណនីឡើងវិញ",
      message: nextState
        ? `តើអ្នកពិតជាចង់ផ្អាកគណនី "${targetUser.fullName}" ទាំងមូលបណ្តោះអាសន្នមែនទេ? អតិថិជននឹងមិនអាចប្រើប្រាស់ ឬផ្ទេរប្រាក់បានទេ។`
        : `តើអ្នកចង់បើកដំណើរការគណនី "${targetUser.fullName}" ឡើងវិញមែនទេ?`,
      tone: nextState ? "danger" : "success",
      confirmLabel: nextState ? "ផ្អាកគណនី" : "បើកឡើងវិញ",
      onConfirm: async () => {
        await updateDoc(doc(db, "users", targetUser.id), {
          isSuspended: nextState,
        });
        await logAdminAction({
          action: nextState ? "SUSPEND_ACCOUNT" : "UNSUSPEND_ACCOUNT",
          targetName: targetUser.fullName || targetUser.phone || targetUser.id,
          targetUid: targetUser.id,
          details: nextState
            ? `ផ្អាកគណនីទាំងមូលបណ្តោះអាសន្ន (${targetUser.accountNumber || ""})`
            : `បើកដំណើរការគណនីឡើងវិញ (${targetUser.accountNumber || ""})`,
        });
        setStatusBanner(
          nextState
            ? `បានផ្អាកគណនីរបស់ ${targetUser.fullName} បណ្តោះអាសន្នរួចរាល់!`
            : `បានបើកដំណើរការគណនីរបស់ ${targetUser.fullName} ឡើងវិញរួចរាល់!`
        );
      },
    });
  }

  async function handleToggleKycVerified(targetUser) {
    const nextState = !targetUser.kycVerified;
    await updateDoc(doc(db, "users", targetUser.id), {
      kycVerified: nextState,
      kycVerifiedAt: nextState ? serverTimestamp() : null,
    });
    await logAdminAction({
      action: nextState ? "VERIFY_KYC" : "REVOKE_KYC",
      targetName: targetUser.fullName || targetUser.phone || targetUser.id,
      targetUid: targetUser.id,
      details: nextState
        ? "បញ្ជាក់ផ្ទៀងផ្ទាត់អត្តសញ្ញាណ (KYC Verified)"
        : "ដកស្លាក KYC Verified ពីគណនី",
    });
    setStatusBanner(
      nextState
        ? `បានបញ្ជាក់ KYC Verified ជូន ${targetUser.fullName} រួចរាល់!`
        : `បានដកស្លាក KYC Verified ពី ${targetUser.fullName}`
    );
  }

  async function handleUpdateDailyLimit(e) {
    e.preventDefault();
    if (!selectedUser) return;
    const parsed = parseFloat(dailyLimitInput);
    if (isNaN(parsed) || parsed < 0) {
      showNoticeDialog("សូមបញ្ចូលចំនួនទឹកប្រាក់ត្រឹមត្រូវ (0 = គ្មានកំណត់)");
      return;
    }

    setIsSavingLimit(true);
    try {
      await updateDoc(doc(db, "users", selectedUser.id), {
        dailyTransferLimitUsd: parsed,
      });
      await logAdminAction({
        action: "UPDATE_DAILY_LIMIT",
        targetName: selectedUser.fullName || selectedUser.phone || selectedUser.id,
        targetUid: selectedUser.id,
        details:
          parsed > 0
            ? `កំណត់កម្រិតផ្ទេរប្រចាំថ្ងៃជា $${parsed.toFixed(0)} USD/ថ្ងៃ`
            : "ដកកម្រិតផ្ទេរប្រចាំថ្ងៃ (គ្មានកំណត់)",
      });
      setStatusBanner(
        parsed > 0
          ? `បានកំណត់កម្រិតផ្ទេរប្រចាំថ្ងៃរបស់ ${selectedUser.fullName} ជា $${parsed.toFixed(0)} USD`
          : `បានកំណត់គណនី ${selectedUser.fullName} ជាគ្មានកម្រិតប្រចាំថ្ងៃ`
      );
    } catch (err) {
      showNoticeDialog("មិនអាចកែប្រែកម្រិតប្រចាំថ្ងៃបានទេ៖ " + err.message);
    } finally {
      setIsSavingLimit(false);
    }
  }

  async function handleSaveBankConfig(e) {
    e.preventDefault();
    const buy = Number(bankConfig.usdToKhrBuy);
    const sell = Number(bankConfig.usdToKhrSell);
    const r3 = Number(bankConfig.fdRate3m);
    const r6 = Number(bankConfig.fdRate6m);
    const r12 = Number(bankConfig.fdRate12m);
    const defLimit = Number(bankConfig.defaultDailyLimitUsd);

    if (buy <= 0 || sell <= 0 || r3 < 0 || r6 < 0 || r12 < 0 || defLimit < 0) {
      showNoticeDialog("សូមបញ្ចូលតម្លៃអត្រា និងលេខឱ្យបានត្រឹមត្រូវ");
      return;
    }

    setIsSavingConfig(true);
    try {
      const adminName = adminProfile?.fullName || user?.email || "Admin";
      await setDoc(
        doc(db, "settings", "bank_config"),
        {
          usdToKhrBuy: buy,
          usdToKhrSell: sell,
          fdRate3m: r3,
          fdRate6m: r6,
          fdRate12m: r12,
          defaultDailyLimitUsd: defLimit,
          maintenanceMode: Boolean(bankConfig.maintenanceMode),
          updatedAt: serverTimestamp(),
          updatedBy: adminName,
        },
        { merge: true }
      );

      await logAdminAction({
        action: "UPDATE_SETTINGS",
        targetName: "settings/bank_config",
        details: `FX ទិញ=${buy}៛ / លក់=${sell}៛ • FD(3m:${r3}%, 6m:${r6}%, 12m:${r12}%) • Maintenance=${bankConfig.maintenanceMode ? "ON" : "OFF"
          }`,
      });

      setStatusBanner("បានរក្សាទុកការកំណត់អត្រាប្តូរប្រាក់ និងប្រព័ន្ធធនាគារចូល Firestore រួចរាល់!");
    } catch (err) {
      showNoticeDialog("មិនអាចរក្សាទុកការកំណត់បានទេ (សូមពិនិត្យ Firestore Rules)៖ " + err.message);
    } finally {
      setIsSavingConfig(false);
    }
  }

  function handleResetPin(targetUser) {
    showConfirmDialog({
      title: "កំណត់លេខ PIN ឡើងវិញ (Reset PIN)",
      message: `តើអ្នកពិតជាចង់កំណត់លេខ PIN របស់ "${targetUser.fullName}" ឡើងវិញមែនទេ? App Lock នឹងត្រូវបិទបណ្តោះអាសន្ន ដើម្បីឱ្យអតិថិជនអាចកំណត់ PIN ថ្មីបាន។`,
      tone: "warning",
      confirmLabel: "Reset PIN",
      onConfirm: async () => {
        await updateDoc(doc(db, "users", targetUser.id), {
          pin: "",
          appLockEnabled: false,
        });
        await logAdminAction({
          action: "RESET_PIN",
          targetName: targetUser.fullName || targetUser.phone || targetUser.id,
          targetUid: targetUser.id,
          details: "លុបលេខ PIN ចាស់ និងបិទ App Lock បណ្តោះអាសន្ន",
        });
        setStatusBanner(`បានកំណត់លេខ PIN របស់ ${targetUser.fullName} ឡើងវិញរួចរាល់!`);
      },
    });
  }

  async function handleAdminDeposit(e) {
    e.preventDefault();
    const amt = parseFloat(depositAmount);
    if (!depositTarget || isNaN(amt) || amt <= 0) return;
    if (String(depositTarget.role || "").toLowerCase() === "admin") {
      showNoticeDialog("តាមគោលការណ៍សុវត្ថិភាពធនាគារ មិនអនុញ្ញាតឱ្យដាក់ប្រាក់ចូលគណនី Admin ដោយផ្ទាល់ទេ!");
      return;
    }

    setIsDepositing(true);
    try {
      const isKhr = depositCurrency === "KHR";
      const balanceField = isKhr ? "balanceKhr" : "balance";
      const receiverAcc =
        isKhr && depositTarget.accountNumberKhr
          ? depositTarget.accountNumberKhr
          : depositTarget.accountNumber || "";
      const amtDisplay = isKhr ? formatKhr(amt) : `$${amt.toFixed(2)}`;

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

      await logAdminAction({
        action: "DEPOSIT",
        targetName: depositTarget.fullName || depositTarget.phone || depositTarget.id,
        targetUid: depositTarget.id,
        details: `ដាក់ប្រាក់ ${amtDisplay} ចូលគណនី ${receiverAcc}`,
      });

      setStatusBanner(`បានដាក់ប្រាក់ ${amtDisplay} ជូន ${depositTarget.fullName} រួចរាល់!`);
      setDepositTarget(null);
      setDepositAmount("");
    } catch (err) {
      showNoticeDialog("មានបញ្ហា៖ " + err.message);
    } finally {
      setIsDepositing(false);
    }
  }

  async function handleAdminWithdraw(e) {
    e.preventDefault();
    const amt = parseFloat(withdrawAmount);
    if (!selectedUser || isNaN(amt) || amt <= 0) return;
    if (String(selectedUser.role || "").toLowerCase() === "admin") {
      showNoticeDialog("មិនអាចដកប្រាក់ពីគណនី Admin តាមប្រព័ន្ធនេះបានទេ!");
      return;
    }

    const isKhr = withdrawCurrency === "KHR";
    const currentBal = Number(isKhr ? selectedUser.balanceKhr || 0 : selectedUser.balance || 0);
    if (amt > currentBal) {
      showNoticeDialog(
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
      const amtDisplay = isKhr ? formatKhr(amt) : `$${amt.toFixed(2)}`;
      const finalNote =
        withdrawNote.trim() ||
        `ដកប្រាក់ / កែតម្រូវសមតុល្យដោយ Admin (${withdrawCurrency})`;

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
        note: finalNote,
        timestamp: serverTimestamp(),
      });

      await logAdminAction({
        action: "WITHDRAW",
        targetName: selectedUser.fullName || selectedUser.phone || selectedUser.id,
        targetUid: selectedUser.id,
        details: `ដកប្រាក់ ${amtDisplay} ពីគណនី ${senderAcc} • ${finalNote}`,
      });

      setStatusBanner(`បានដកប្រាក់ ${amtDisplay} ពីគណនី ${selectedUser.fullName} រួចរាល់!`);
      setWithdrawAmount("");
      setWithdrawNote("");
    } catch (err) {
      showNoticeDialog("មានបញ្ហា៖ " + err.message);
    } finally {
      setIsWithdrawing(false);
    }
  }

  async function handlePublishAnnouncement(e) {
    e.preventDefault();
    if (!titleKm.trim() || !bodyKm.trim()) return;

    setIsPublishing(true);
    try {
      const cleanTag = tag.trim() || "សេចក្តីប្រកាស";
      const cleanTitleKm = titleKm.trim();
      await addDoc(collection(db, "announcements"), {
        tag: cleanTag,
        titleKm: cleanTitleKm,
        titleEn: titleEn.trim() || cleanTitleKm,
        bodyKm: bodyKm.trim(),
        bodyEn: bodyEn.trim() || bodyKm.trim(),
        createdAt: serverTimestamp(),
      });

      await logAdminAction({
        action: "PUBLISH_ANNOUNCEMENT",
        targetName: cleanTag,
        details: `បង្ហោះសេចក្តីប្រកាស៖ ${cleanTitleKm}`,
      });

      setTitleKm("");
      setTitleEn("");
      setBodyKm("");
      setBodyEn("");
      setStatusBanner("បានបង្ហោះសេចក្តីប្រកាសទៅកាន់កម្មវិធីទូរសព្ទទាំងអស់រួចរាល់!");
    } catch (err) {
      showNoticeDialog("មិនអាចបង្ហោះបានទេ (សូមពិនិត្យ Firestore Rules)៖ " + err.message);
    } finally {
      setIsPublishing(false);
    }
  }

  function handleDeleteAnnouncement(item) {
    showConfirmDialog({
      title: "លុបសេចក្តីប្រកាស",
      message: `តើអ្នកពិតជាចង់លុបសេចក្តីប្រកាស "${item.titleKm || ""}" មែនទេ?`,
      tone: "danger",
      confirmLabel: "លុបចោល",
      onConfirm: async () => {
        await deleteDoc(doc(db, "announcements", item.id));
        await logAdminAction({
          action: "DELETE_ANNOUNCEMENT",
          targetName: item.tag || "សេចក្តីប្រកាស",
          details: `លុបសេចក្តីប្រកាស៖ ${item.titleKm || item.id}`,
        });
        setStatusBanner("បានលុបសេចក្តីប្រកាសរួចរាល់!");
      },
    });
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
    <div className={`app-shell ${darkMode ? "dark" : ""}`}>
      <header className="topbar">
        <div className="brand">
          <Building2 size={26} />
          <div>
            <h1>MY BANK — ADMIN DASHBOARD</h1>
            <span>ប្រព័ន្ធគ្រប់គ្រងធនាគារឌីជីថលពេលជាក់ស្តែង</span>
          </div>
        </div>
        <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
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
            type="button"
            className="btn btn-theme"
            onClick={() => setDarkMode((prev) => !prev)}
            title={darkMode ? "ប្តូរទៅផ្ទៃភ្លឺ (Light Mode)" : "ប្តូរទៅផ្ទៃងងឹត (Dark Mode)"}
          >
            {darkMode ? <Sun size={15} /> : <Moon size={15} />}
            {darkMode ? "Light" : "Dark"}
          </button>
          <button
            className="btn btn-outline"
            style={{ padding: "7px 12px" }}
            onClick={() =>
              showConfirmDialog({
                title: "បញ្ជាក់ការចាកចេញ",
                message: "តើអ្នកពិតជាចង់ចាកចេញពីប្រព័ន្ធ My Bank Admin Dashboard មែនទេ?",
                tone: "danger",
                confirmLabel: "ចាកចេញ",
                onConfirm: () => signOut(auth),
              })
            }
          >
            <LogOut size={15} />
            ចាកចេញ
          </button>
        </div>
      </header>

      {/* 7 Separate Navigation Tabs */}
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
          className={`nav-tab ${activeTab === "interbank" ? "active" : ""}`}
          onClick={() => setActiveTab("interbank")}
        >
          <ArrowLeftRight size={17} />
          ឆ្លងធនាគារ ({interbankStats.total})
        </button>
        <button
          className={`nav-tab ${activeTab === "deposits" ? "active" : ""}`}
          onClick={() => setActiveTab("deposits")}
        >
          <PiggyBank size={17} />
          បញ្ញើមានកាលកំណត់ ({fixedDeposits.length})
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
        <button
          className={`nav-tab ${activeTab === "audit" ? "active" : ""}`}
          onClick={() => setActiveTab("audit")}
        >
          <ClipboardList size={17} />
          កំណត់ត្រា Admin ({auditLogs.length})
        </button>
        <button
          className={`nav-tab ${activeTab === "settings" ? "active" : ""}`}
          onClick={() => setActiveTab("settings")}
        >
          <Settings size={17} />
          ការកំណត់
        </button>
      </nav>

      <main className="main-container">
        {bankConfig.maintenanceMode && (
          <div className="alert-error" style={{ display: "flex", alignItems: "center", gap: 8 }}>
            <ShieldAlert size={18} />
            <span>
              <strong>ប្រព័ន្ធកំពុងស្ថិតក្នុងរបៀបថែទាំ (Maintenance Mode ON)</strong> — អាចបិទវិញបានក្នុងផ្ទាំង <strong>ការកំណត់</strong>។
            </span>
          </div>
        )}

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
                color: "inherit",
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
                  <div className="kpi-label">
                    អតិថិជនសរុប (KYC: {stats.kycCount} • Admin: {stats.adminCount})
                  </div>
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
                  <span className="muted-text" style={{ fontSize: 12 }}>
                    សរុប {stats.totalTx} ប្រតិបត្តិការ
                  </span>
                </div>

                {analytics.byType.length === 0 ? (
                  <p className="muted-text" style={{ fontSize: 13 }}>
                    មិនទាន់មានទិន្នន័យវិភាគ
                  </p>
                ) : (
                  analytics.byType.map((item) => (
                    <div className="chart-row" key={item.type}>
                      <div className="chart-row-head">
                        <span style={{ fontWeight: 600 }}>{item.label}</span>
                        <span className="muted-text" style={{ fontSize: 12 }}>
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
                  <span className="muted-text" style={{ fontSize: 12 }}>
                    ចំនួនប្រតិបត្តិការ/ថ្ងៃ
                  </span>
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
                  <div style={{ fontSize: 12.5, fontWeight: 700 }}>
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

            {/* INTERBANK LIVE STATUS + FRAUD/RISK MONITOR */}
            <div className="analytics-grid" style={{ marginTop: 20 }}>
              <div className="panel" style={{ marginBottom: 0 }}>
                <div className="panel-header">
                  <h2 className="panel-title">
                    <Landmark size={18} color="#0d9488" />
                    ស្ថានភាព Gateway & ទូទាត់ឆ្លងធនាគារ
                  </h2>
                  <button
                    type="button"
                    className="btn btn-outline"
                    style={{ padding: "5px 10px", fontSize: 12 }}
                    onClick={checkGatewayHealth}
                  >
                    <RefreshCw size={13} />
                    Ping
                  </button>
                </div>

                <div className="gateway-card" style={{ marginBottom: 12 }}>
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 8 }}>
                    <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                      <span
                        className={`status-dot ${gatewayHealth.status === "online"
                            ? "status-dot-online"
                            : "status-dot-offline"
                          }`}
                      />
                      <strong>MYBANK Interbank Gateway</strong>
                    </div>
                    <span
                      className={`badge ${gatewayHealth.status === "online" ? "badge-active" : "badge-khr"
                        }`}
                    >
                      {gatewayHealth.status === "online"
                        ? `ONLINE • ${gatewayHealth.latencyMs}ms`
                        : gatewayHealth.status === "checking"
                          ? "CHECKING..."
                          : "OFFLINE"}
                    </span>
                  </div>
                  <small className="muted-text">{MYBANK_GATEWAY_BASE}/interbank_gateway</small>
                </div>

                <div className="admin-metrics-row">
                  <div>
                    <div style={{ fontSize: 11, color: "#64748b", fontWeight: 600 }}>
                      ឆ្លងធនាគារចូល (IN)
                    </div>
                    <div style={{ fontSize: 16, fontWeight: 800, color: "#16a34a" }}>
                      +${interbankStats.inUsd.toFixed(2)}
                    </div>
                  </div>
                  <div>
                    <div style={{ fontSize: 11, color: "#64748b", fontWeight: 600 }}>
                      ឆ្លងធនាគារចេញ (OUT)
                    </div>
                    <div style={{ fontSize: 16, fontWeight: 800, color: "#dc2626" }}>
                      -${interbankStats.outUsd.toFixed(2)}
                    </div>
                  </div>
                </div>
              </div>

              <div className="panel" style={{ marginBottom: 0 }}>
                <div className="panel-header">
                  <h2 className="panel-title">
                    <AlertTriangle size={18} color="#ea580c" />
                    ការត្រួតពិនិត្យហានិភ័យ (Risk & Fraud Monitor)
                  </h2>
                  <span
                    className={`badge ${riskSummary.totalFlags > 0 ? "badge-frozen" : "badge-active"
                      }`}
                  >
                    {riskSummary.totalFlags} Flags
                  </span>
                </div>

                <div className="risk-grid">
                  <div className={`risk-box ${riskSummary.highValueTxs.length > 0 ? "" : "ok"}`}>
                    <div style={{ fontSize: 12, fontWeight: 700 }}>
                      ប្រតិបត្តិការធំ (≥ $500 / 2M៛)
                    </div>
                    <div style={{ fontSize: 20, fontWeight: 800, marginTop: 4 }}>
                      {riskSummary.highValueTxs.length} ដង
                    </div>
                  </div>
                  <div className={`risk-box ${riskSummary.failedInterbankTxs.length > 0 ? "danger" : "ok"}`}>
                    <div style={{ fontSize: 12, fontWeight: 700 }}>
                      ឆ្លងធនាគារបរាជ័យ / Refund
                    </div>
                    <div style={{ fontSize: 20, fontWeight: 800, marginTop: 4 }}>
                      {riskSummary.failedInterbankTxs.length} ដង
                    </div>
                  </div>
                  <div className={`risk-box ${riskSummary.suspendedAccounts.length > 0 ? "danger" : "ok"}`}>
                    <div style={{ fontSize: 12, fontWeight: 700 }}>
                      គណនីផ្អាក / កាតបង្កក
                    </div>
                    <div style={{ fontSize: 20, fontWeight: 800, marginTop: 4 }}>
                      {riskSummary.suspendedAccounts.length} / {riskSummary.frozenCardAccounts.length}
                    </div>
                  </div>
                </div>
              </div>
            </div>

            {/* TOP 5 CUSTOMERS */}
            <div className="panel" style={{ marginTop: 20 }}>
              <div className="panel-header">
                <h2 className="panel-title">
                  <Award size={18} color="#7c3aed" />
                  អតិថិជនសកម្ម និងសមតុល្យខ្ពស់បំផុត (Top 5 Customers)
                </h2>
                <button
                  type="button"
                  className="btn btn-outline"
                  style={{ padding: "6px 12px", fontSize: 12 }}
                  onClick={() => setActiveTab("users")}
                >
                  មើលទាំងអស់
                </button>
              </div>

              <div className="table-wrap">
                <table>
                  <thead>
                    <tr>
                      <th>#</th>
                      <th>ឈ្មោះអតិថិជន</th>
                      <th>លេខគណនី USD</th>
                      <th>សមតុល្យ USD</th>
                      <th>សមតុល្យ KHR</th>
                      <th>ប្រតិបត្តិការ</th>
                    </tr>
                  </thead>
                  <tbody>
                    {topCustomers.map((u, idx) => (
                      <tr key={u.id}>
                        <td style={{ fontWeight: 800 }}>{idx + 1}</td>
                        <td>
                          <button
                            type="button"
                            className="user-link"
                            onClick={() => openCustomerDetail(u)}
                          >
                            {u.fullName || "-"}
                          </button>
                          {u.kycVerified && (
                            <span className="badge badge-kyc" style={{ marginLeft: 6 }}>
                              KYC
                            </span>
                          )}
                        </td>
                        <td>{u.accountNumber || "-"}</td>
                        <td style={{ fontWeight: 700, color: "#16a34a" }}>
                          ${Number(u.balance || 0).toFixed(2)}
                        </td>
                        <td style={{ fontWeight: 700, color: "#0284c7" }}>
                          {formatKhr(u.balanceKhr)}
                        </td>
                        <td>{u.txCount} ដង</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </div>
          </>
        )}

        {/* PAGE 2: LIVE TRANSACTIONS + DATE RANGE & TYPE FILTER + EXCEL EXPORT */}
        {activeTab === "transactions" && (
          <div className="panel">
            <div className="panel-header">
              <h2 className="panel-title">
                ប្រតិបត្តិការធនាគារពេលជាក់ស្តែង ({filteredTransactions.length})
              </h2>
              <div style={{ display: "flex", gap: 8, flexWrap: "wrap", alignItems: "center" }}>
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

            {/* Filter Bar: Type Dropdown + Date Range + Search */}
            <div className="filter-bar">
              <div className="filter-item">
                <label className="label">ប្រភេទប្រតិបត្តិការ</label>
                <select
                  className="select"
                  value={txTypeFilter}
                  onChange={(e) => setTxTypeFilter(e.target.value)}
                >
                  <option value="ALL">គ្រប់ប្រភេទទាំងអស់</option>
                  {availableTxTypes.map((typeKey) => (
                    <option key={typeKey} value={typeKey}>
                      {TX_TYPE_META[typeKey]?.label || typeKey.toUpperCase()}
                    </option>
                  ))}
                </select>
              </div>

              <div className="filter-item">
                <label className="label">ពីថ្ងៃទី (From Date)</label>
                <input
                  type="date"
                  className="input"
                  value={txDateFrom}
                  onChange={(e) => setTxDateFrom(e.target.value)}
                />
              </div>

              <div className="filter-item">
                <label className="label">ដល់ថ្ងៃទី (To Date)</label>
                <input
                  type="date"
                  className="input"
                  value={txDateTo}
                  onChange={(e) => setTxDateTo(e.target.value)}
                />
              </div>

              <div className="filter-item" style={{ flex: "1.4 1 210px" }}>
                <label className="label">ស្វែងរក</label>
                <input
                  className="input"
                  placeholder="ឈ្មោះ លេខគណនី ឬកំណត់ចំណាំ..."
                  value={txSearch}
                  onChange={(e) => setTxSearch(e.target.value)}
                />
              </div>

              {hasActiveTxFilters && (
                <button
                  type="button"
                  className="btn btn-outline"
                  onClick={resetTxFilters}
                  style={{ height: 40 }}
                >
                  <X size={15} />
                  សម្អាតតម្រង
                </button>
              )}
            </div>

            <div className="table-wrap">
              <table>
                <thead>
                  <tr>
                    <th style={{ width: 52 }}>ល.រ</th>
                    <th>ប្រភេទ</th>
                    <th>អ្នកផ្ញើ</th>
                    <th>អ្នកទទួល / សេវាកម្ម</th>
                    <th>ទឹកប្រាក់</th>
                    <th>រូបិយប័ណ្ណ</th>
                    <th>កាលបរិច្ឆេទ</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredTransactions.map((tx, idx) => {
                    const isKhr = tx.currency === "KHR";
                    const amtText =
                      tx.type === "exchange"
                        ? `${tx.amount} ${tx.fromCurrency} → ${tx.receivedAmount} ${tx.toCurrency}`
                        : isKhr
                          ? formatKhr(tx.amount)
                          : `$${Number(tx.amount || 0).toFixed(2)}`;

                    return (
                      <tr key={tx.id}>
                        <td className="muted-text" style={{ fontWeight: 700 }}>{idx + 1}</td>
                        <td style={{ fontWeight: 700, textTransform: "uppercase" }}>
                          {tx.type || "transfer"}
                        </td>
                        <td>
                          <div>{tx.senderName || "-"}</div>
                          <small className="muted-text">
                            {tx.senderAccount || ""}
                          </small>
                        </td>
                        <td>
                          <div>{tx.receiverName || tx.provider || "-"}</div>
                          <small className="muted-text">
                            {tx.receiverAccount || tx.note || ""}
                          </small>
                        </td>
                        <td style={{ fontWeight: 800, color: "#0284c7" }}>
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
                        <td className="muted-text" style={{ fontSize: 12.5 }}>
                          {formatDate(tx.timestamp)}
                        </td>
                      </tr>
                    );
                  })}
                  {filteredTransactions.length === 0 && (
                    <tr>
                      <td
                        colSpan={7}
                        className="muted-text"
                        style={{ textAlign: "center", padding: 28 }}
                      >
                        មិនមានទិន្នន័យប្រតិបត្តិការតាមលក្ខខណ្ឌចម្រោះទេ
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* PAGE 3: INTER-BANK CLEARING / MINI-BAKONG HUB */}
        {activeTab === "interbank" && (
          <>
            {/* PARTNER BANKS & GATEWAY MONITOR */}
            <div className="panel">
              <div className="panel-header">
                <h2 className="panel-title">
                  <Landmark size={18} color="#0d9488" />
                  ស្ថានភាព Gateway & ធនាគារដៃគូ (Partner Banks Registry)
                </h2>
                <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={checkGatewayHealth}
                    disabled={gatewayHealth.status === "checking"}
                  >
                    {gatewayHealth.status === "online" ? (
                      <Wifi size={15} color="#16a34a" />
                    ) : (
                      <WifiOff size={15} color="#dc2626" />
                    )}
                    {gatewayHealth.status === "checking" ? "កំពុង Ping..." : "Test Gateway"}
                  </button>
                  <button
                    type="button"
                    className="btn btn-primary"
                    onClick={() => setShowAddBankForm((v) => !v)}
                  >
                    <PlusCircle size={15} />
                    បន្ថែមធនាគារដៃគូ
                  </button>
                </div>
              </div>

              {showAddBankForm && (
                <form className="quick-deposit-box" onSubmit={handleSavePartnerBank}>
                  <div style={{ flex: "1 1 120px" }}>
                    <label className="label">Bank Code *</label>
                    <input
                      className="input"
                      placeholder="DEMOBANK"
                      value={bankFormCode}
                      onChange={(e) => setBankFormCode(e.target.value)}
                      required
                    />
                  </div>
                  <div style={{ flex: "1 1 160px" }}>
                    <label className="label">Name (EN)</label>
                    <input
                      className="input"
                      placeholder="Demo Bank"
                      value={bankFormNameEn}
                      onChange={(e) => setBankFormNameEn(e.target.value)}
                    />
                  </div>
                  <div style={{ flex: "1 1 160px" }}>
                    <label className="label">KHQR GUI</label>
                    <input
                      className="input"
                      placeholder="demobank@khqr"
                      value={bankFormKhqrGui}
                      onChange={(e) => setBankFormKhqrGui(e.target.value)}
                    />
                  </div>
                  <div style={{ flex: "2 1 240px" }}>
                    <label className="label">Gateway URL</label>
                    <input
                      className="input"
                      placeholder="https://.../interbank_gateway"
                      value={bankFormGatewayUrl}
                      onChange={(e) => setBankFormGatewayUrl(e.target.value)}
                    />
                  </div>
                  <div style={{ display: "flex", gap: 8 }}>
                    <button type="submit" className="btn btn-success" disabled={isSavingBank}>
                      <Save size={15} />
                      {isSavingBank ? "កំពុងរក្សាទុក..." : "រក្សាទុក"}
                    </button>
                    <button
                      type="button"
                      className="btn btn-outline"
                      onClick={() => setShowAddBankForm(false)}
                    >
                      បិទ
                    </button>
                  </div>
                </form>
              )}

              <div className="gateway-grid" style={{ marginBottom: 0 }}>
                <div className="gateway-card">
                  <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                    <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                      <span
                        className={`status-dot ${gatewayHealth.status === "online" ? "status-dot-online" : "status-dot-offline"
                          }`}
                      />
                      <strong>MYBANK (Our Gateway)</strong>
                    </div>
                    <span
                      className={`badge ${gatewayHealth.status === "online" ? "badge-active" : "badge-khr"
                        }`}
                    >
                      {gatewayHealth.status === "online"
                        ? `ONLINE • ${gatewayHealth.latencyMs}ms`
                        : gatewayHealth.status.toUpperCase()}
                    </span>
                  </div>
                  <small className="muted-text">GUI: mybank@khqr • {MYBANK_GATEWAY_BASE}</small>
                </div>

                {(banksList.length > 0
                  ? banksList
                  : [
                    {
                      id: "DEMOBANK",
                      code: "DEMOBANK",
                      nameEn: "Demo Bank",
                      khqrGui: "demobank@khqr",
                      gatewayUrl:
                        "https://rxlluffdibfoclobmsne.supabase.co/functions/v1/interbank_gateway",
                      isActive: true,
                    },
                  ]
                ).map((bank) => {
                  const active = bank.isActive !== false;
                  return (
                    <div key={bank.id} className="gateway-card">
                      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", gap: 8 }}>
                        <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
                          <span className={`status-dot ${active ? "status-dot-online" : "status-dot-offline"}`} />
                          <strong>{bank.code || bank.id}</strong>
                          <small className="muted-text">({bank.nameEn || "-"})</small>
                        </div>
                        <button
                          type="button"
                          className={`btn ${active ? "btn-outline" : "btn-success"}`}
                          style={{ padding: "4px 10px", fontSize: 11.5 }}
                          onClick={() => handleToggleBankActive(bank)}
                        >
                          {active ? "Active • ចុចដើម្បីបិទ" : "Inactive • ចុចដើម្បីបើក"}
                        </button>
                      </div>
                      <small className="muted-text">
                        GUI: {bank.khqrGui || "-"} {bank.gatewayUrl ? `• ${bank.gatewayUrl}` : ""}
                      </small>
                    </div>
                  );
                })}
              </div>
            </div>

            <div className="kpi-grid">
              <div className="kpi-card">
                <div
                  className="kpi-icon"
                  style={{ background: "#fee2e2", color: "#dc2626" }}
                >
                  <ArrowUpRight size={22} />
                </div>
                <div>
                  <div className="kpi-label">
                    ប្រាក់ចេញ (MYBANK → DEMOBANK) • {interbankStats.outCount} ដង
                  </div>
                  <div className="kpi-value" style={{ fontSize: 19 }}>
                    ${interbankStats.outUsd.toFixed(2)}
                  </div>
                  {interbankStats.outKhr > 0 && (
                    <small className="muted-text" style={{ fontWeight: 600 }}>
                      + {formatKhr(interbankStats.outKhr)}
                    </small>
                  )}
                </div>
              </div>

              <div className="kpi-card">
                <div
                  className="kpi-icon"
                  style={{ background: "#dcfce7", color: "#16a34a" }}
                >
                  <ArrowDownLeft size={22} />
                </div>
                <div>
                  <div className="kpi-label">
                    ប្រាក់ចូល (DEMOBANK → MYBANK) • {interbankStats.inCount} ដង
                  </div>
                  <div className="kpi-value" style={{ fontSize: 19 }}>
                    ${interbankStats.inUsd.toFixed(2)}
                  </div>
                  {interbankStats.inKhr > 0 && (
                    <small className="muted-text" style={{ fontWeight: 600 }}>
                      + {formatKhr(interbankStats.inKhr)}
                    </small>
                  )}
                </div>
              </div>

              <div className="kpi-card">
                <div
                  className="kpi-icon"
                  style={{ background: "#e0f2fe", color: "#0284c7" }}
                >
                  <Scale size={22} />
                </div>
                <div>
                  <div className="kpi-label">ទូទាត់សុទ្ធ (Net Settlement — MYBANK)</div>
                  <div
                    className="kpi-value"
                    style={{
                      fontSize: 19,
                      color: interbankStats.netUsd >= 0 ? "#16a34a" : "#dc2626",
                    }}
                  >
                    {interbankStats.netUsd >= 0 ? "+" : "-"}$
                    {Math.abs(interbankStats.netUsd).toFixed(2)}
                  </div>
                  <small className="muted-text" style={{ fontWeight: 600 }}>
                    {interbankStats.netKhr !== 0
                      ? `KHR: ${interbankStats.netKhr >= 0 ? "+" : "-"}${formatKhr(
                        Math.abs(interbankStats.netKhr)
                      )}`
                      : interbankStats.netUsd >= 0
                        ? "DEMOBANK ជំពាក់ MYBANK"
                        : "MYBANK ជំពាក់ DEMOBANK"}
                  </small>
                </div>
              </div>

              <div className="kpi-card">
                <div
                  className="kpi-icon"
                  style={{ background: "#ffedd5", color: "#c2410c" }}
                >
                  <Clock size={22} />
                </div>
                <div>
                  <div className="kpi-label">កំពុងរង់ចាំទូទាត់ (PENDING)</div>
                  <div className="kpi-value">{interbankStats.pendingCount} ប្រតិបត្តិការ</div>
                  {lastInterbankSync && (
                    <small className="muted-text">
                      អាប់ដេត៖{" "}
                      {lastInterbankSync.toLocaleTimeString("en-GB", {
                        hour: "2-digit",
                        minute: "2-digit",
                        second: "2-digit",
                      })}
                    </small>
                  )}
                </div>
              </div>
            </div>

            <div className="panel">
              <div className="panel-header">
                <h2 className="panel-title">
                  <ArrowLeftRight size={18} color="#005b96" />
                  ប្រព័ន្ធទូទាត់ឆ្លងធនាគារ — Interbank Hub ({filteredInterbank.length})
                </h2>

                <div style={{ display: "flex", gap: 8, flexWrap: "wrap", alignItems: "center" }}>
                  {[
                    { id: "ALL", label: "ទាំងអស់" },
                    { id: "OUT", label: "ចេញ (MYBANK →)" },
                    { id: "IN", label: "ចូល (→ MYBANK)" },
                  ].map((dir) => (
                    <button
                      key={dir.id}
                      type="button"
                      className={`btn ${interbankDirFilter === dir.id ? "btn-primary" : "btn-outline"
                        }`}
                      onClick={() => setInterbankDirFilter(dir.id)}
                    >
                      {dir.label}
                    </button>
                  ))}

                  <select
                    className="select"
                    style={{ width: "auto", minWidth: 135 }}
                    value={interbankStatusFilter}
                    onChange={(e) => setInterbankStatusFilter(e.target.value)}
                  >
                    <option value="ALL">គ្រប់ស្ថានភាព</option>
                    <option value="SUCCESS">SUCCESS</option>
                    <option value="PENDING">PENDING</option>
                    <option value="FAILED">FAILED</option>
                  </select>

                  <div style={{ minWidth: 200 }}>
                    <input
                      className="input"
                      placeholder="ស្វែងរក Tx Ref, ឈ្មោះ ឬគណនី..."
                      value={interbankSearch}
                      onChange={(e) => setInterbankSearch(e.target.value)}
                    />
                  </div>

                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={fetchInterbankClearing}
                  >
                    <RefreshCw size={15} />
                    ផ្ទុកឡើងវិញ
                  </button>

                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={handlePrintInterbankPdf}
                    disabled={filteredInterbank.length === 0}
                  >
                    <Printer size={15} />
                    បោះពុម្ព / PDF
                  </button>

                  <button
                    type="button"
                    className="btn btn-success"
                    onClick={handleExportInterbankExcel}
                    disabled={filteredInterbank.length === 0}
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
                      <th style={{ width: 52 }}>ល.រ</th>
                      <th>លេខយោង (Tx Ref)</th>
                      <th>ទិសដៅធនាគារ</th>
                      <th>អ្នកផ្ញើ</th>
                      <th>គណនីអ្នកទទួល</th>
                      <th>ទឹកប្រាក់</th>
                      <th>ស្ថានភាព</th>
                      <th>កាលបរិច្ឆេទ</th>
                    </tr>
                  </thead>
                  <tbody>
                    {filteredInterbank.map((item, idx) => {
                      const fromBank = String(item.from_bank || "").toUpperCase();
                      const toBank = String(item.to_bank || "").toUpperCase();
                      const isOutgoing = fromBank === "MYBANK";
                      const isKhr = String(item.currency || "USD").toUpperCase() === "KHR";
                      const status = String(item.status || "SUCCESS").toUpperCase();
                      const isDone = status === "SUCCESS";
                      const isFailed = status === "FAILED";

                      return (
                        <tr key={item.id}>
                          <td className="muted-text" style={{ fontWeight: 700 }}>{idx + 1}</td>
                          <td style={{ fontWeight: 700, fontSize: 12.5 }}>
                            <div>{item.tx_ref || "-"}</div>
                            {item.note && (
                              <small className="muted-text" style={{ fontWeight: 400 }}>
                                {item.note}
                              </small>
                            )}
                          </td>
                          <td>
                            <span
                              className={`badge ${isOutgoing ? "badge-usd" : "badge-admin"
                                }`}
                            >
                              {fromBank} → {toBank}
                            </span>
                          </td>
                          <td>
                            <div style={{ fontWeight: 600 }}>{item.sender_name || "-"}</div>
                            <small className="muted-text">
                              {item.sender_account || ""}
                            </small>
                          </td>
                          <td>
                            <div style={{ fontWeight: 700 }}>{item.to_account || "-"}</div>
                            {item.to_name && (
                              <small className="muted-text">{item.to_name}</small>
                            )}
                          </td>
                          <td
                            style={{
                              fontWeight: 800,
                              color: isFailed
                                ? "#94a3b8"
                                : isOutgoing
                                  ? "#dc2626"
                                  : "#16a34a",
                            }}
                          >
                            {isOutgoing ? "-" : "+"}
                            {isKhr
                              ? formatKhr(item.amount)
                              : `$${Number(item.amount || 0).toFixed(2)}`}
                          </td>
                          <td>
                            <span
                              className={`badge ${isDone
                                ? "badge-active"
                                : isFailed
                                  ? "badge-khr"
                                  : "badge-frozen"
                                }`}
                              style={{
                                display: "inline-flex",
                                alignItems: "center",
                                gap: 4,
                              }}
                            >
                              {isDone ? <CheckCircle2 size={12} /> : <Clock size={12} />}
                              {status}
                            </span>
                          </td>
                          <td className="muted-text" style={{ fontSize: 12.5 }}>
                            {formatIsoDate(item.created_at)}
                          </td>
                        </tr>
                      );
                    })}
                    {filteredInterbank.length === 0 && (
                      <tr>
                        <td
                          colSpan={8}
                          className="muted-text"
                          style={{ textAlign: "center", padding: 28 }}
                        >
                          មិនទាន់មានប្រតិបត្តិការឆ្លងធនាគារនៅឡើយទេ
                        </td>
                      </tr>
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          </>
        )}

        {/* PAGE 3.5: FIXED DEPOSITS PORTFOLIO */}
        {activeTab === "deposits" && (
          <>
            <div className="kpi-grid">
              <div className="kpi-card">
                <div className="kpi-icon" style={{ background: "#dcfce7", color: "#16a34a" }}>
                  <PiggyBank size={22} />
                </div>
                <div>
                  <div className="kpi-label">ប្រាក់បញ្ញើសកម្ម (Active Principal)</div>
                  <div className="kpi-value">${fixedDepositStats.activePrincipal.toFixed(2)}</div>
                </div>
              </div>

              <div className="kpi-card">
                <div className="kpi-icon" style={{ background: "#e0f2fe", color: "#0284c7" }}>
                  <TrendingUp size={22} />
                </div>
                <div>
                  <div className="kpi-label">ការប្រាក់រំពឹងទុក (Expected Interest)</div>
                  <div className="kpi-value">+${fixedDepositStats.expectedInterest.toFixed(2)}</div>
                </div>
              </div>

              <div className="kpi-card">
                <div className="kpi-icon" style={{ background: "#f3e8ff", color: "#7c3aed" }}>
                  <CheckCircle2 size={22} />
                </div>
                <div>
                  <div className="kpi-label">គណនីបញ្ញើកំពុងដំណើរការ</div>
                  <div className="kpi-value">{fixedDepositStats.activeCount} គណនី</div>
                </div>
              </div>

              <div className="kpi-card">
                <div className="kpi-icon" style={{ background: "#ffedd5", color: "#c2410c" }}>
                  <Clock size={22} />
                </div>
                <div>
                  <div className="kpi-label">បញ្ញើបានបិទ / ដករួច</div>
                  <div className="kpi-value">{fixedDepositStats.closedCount} គណនី</div>
                </div>
              </div>
            </div>

            <div className="panel">
              <div className="panel-header">
                <div>
                  <h2 className="panel-title">
                    <PiggyBank size={18} color="#16a34a" />
                    បញ្ជីប្រាក់បញ្ញើមានកាលកំណត់របស់អតិថិជន ({fixedDeposits.length})
                  </h2>
                  <small className="muted-text">
                    អត្រាការប្រាក់បច្ចុប្បន្ន៖ 3M ({bankConfig.fdRate3m}%) • 6M ({bankConfig.fdRate6m}%) • 12M ({bankConfig.fdRate12m}%)
                  </small>
                </div>
                <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                  <button
                    type="button"
                    className="btn btn-outline"
                    onClick={() => loadFixedDeposits(usersList)}
                    disabled={loadingDeposits}
                  >
                    <RefreshCw size={15} />
                    {loadingDeposits ? "កំពុងផ្ទុក..." : "ផ្ទុកឡើងវិញ"}
                  </button>
                  <button
                    type="button"
                    className="btn btn-primary"
                    onClick={() => setActiveTab("settings")}
                  >
                    <Settings size={15} />
                    កែអត្រាការប្រាក់
                  </button>
                </div>
              </div>

              <div className="table-wrap">
                <table>
                  <thead>
                    <tr>
                      <th style={{ width: 52 }}>ល.រ</th>
                      <th>អតិថិជន</th>
                      <th>ប្រាក់ដើម (Principal)</th>
                      <th>រយៈពេល & អត្រា</th>
                      <th>ការប្រាក់រំពឹងទុក</th>
                      <th>ថ្ងៃផុតកំណត់ (Maturity)</th>
                      <th>ស្ថានភាព</th>
                      <th>សកម្មភាព</th>
                    </tr>
                  </thead>
                  <tbody>
                    {fixedDeposits.map((fd, idx) => {
                      const isActive = String(fd.status || "active") === "active";
                      return (
                        <tr key={`${fd.userId}-${fd.id}`}>
                          <td className="muted-text" style={{ fontWeight: 700 }}>{idx + 1}</td>
                          <td>
                            <div style={{ fontWeight: 700 }}>{fd.ownerName}</div>
                            <small className="muted-text">{fd.accountNumber}</small>
                          </td>
                          <td style={{ fontWeight: 800, color: "#16a34a" }}>
                            ${Number(fd.principal || 0).toFixed(2)}
                          </td>
                          <td>
                            {fd.termMonths || 12} ខែ ({fd.annualRate || 0}%/ឆ្នាំ)
                          </td>
                          <td style={{ fontWeight: 700, color: "#0284c7" }}>
                            +${Number(fd.expectedInterest || 0).toFixed(2)}
                          </td>
                          <td className="muted-text" style={{ fontSize: 12.5 }}>
                            {formatDate(fd.maturityDate)}
                          </td>
                          <td>
                            <span className={`badge ${isActive ? "badge-active" : "badge-frozen"}`}>
                              {isActive ? "ACTIVE" : String(fd.status || "CLOSED").toUpperCase()}
                            </span>
                          </td>
                          <td>
                            <button
                              type="button"
                              className="btn btn-outline"
                              style={{ padding: "5px 10px", fontSize: 12 }}
                              onClick={() => fd.userRef && openCustomerDetail(fd.userRef)}
                            >
                              <Eye size={13} />
                              អតិថិជន
                            </button>
                          </td>
                        </tr>
                      );
                    })}
                    {fixedDeposits.length === 0 && (
                      <tr>
                        <td colSpan={8} className="muted-text" style={{ textAlign: "center", padding: 28 }}>
                          {loadingDeposits
                            ? "កំពុងទាញយកទិន្នន័យប្រាក់បញ្ញើ..."
                            : "មិនទាន់មានអតិថិជនបើកគណនីបញ្ញើមានកាលកំណត់នៅឡើយទេ"}
                        </td>
                      </tr>
                    )}
                  </tbody>
                </table>
              </div>
            </div>
          </>
        )}

        {/* PAGE 4: USERS MANAGEMENT + EXCEL EXPORT */}
        {activeTab === "users" && (
          <div className="panel">
            <div className="panel-header">
              <h2 className="panel-title">
                បញ្ជីគណនីអតិថិជនទាំងអស់ (ចុចលើឈ្មោះដើម្បីគ្រប់គ្រង KYC, ផ្អាកគណនី និងកម្រិតប្រចាំថ្ងៃ)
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
              <form className="quick-deposit-box" onSubmit={handleAdminDeposit}>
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

            {adminUsers.length > 0 && (
              <div className="admin-section">
                <div className="admin-section-header">
                  <div className="admin-section-title">
                    <ShieldCheck size={18} color="#4f46e5" />
                    <span>គណនីអ្នកគ្រប់គ្រងប្រព័ន្ធ — System Administrators ({adminUsers.length})</span>
                  </div>
                  <span className="badge badge-admin">
                    <ShieldCheck size={11} /> PRIVILEGED ACCESS
                  </span>
                </div>

                <div className="admin-cards-grid">
                  {adminUsers.map((u) => {
                    const isSelf = u.id === user?.uid;
                    return (
                      <div key={u.id} className="admin-profile-card">
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "flex-start", gap: 12 }}>
                          <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
                            <div className="admin-avatar">
                              <ShieldCheck size={22} />
                            </div>
                            <div>
                              <div style={{ display: "flex", alignItems: "center", gap: 6, flexWrap: "wrap" }}>
                                <button
                                  type="button"
                                  className="user-link"
                                  style={{ fontSize: 15.5, fontWeight: 800 }}
                                  onClick={() => openCustomerDetail(u)}
                                >
                                  {u.fullName || "Admin"}
                                </button>
                                <span className="badge badge-admin">
                                  <ShieldCheck size={11} /> ADMIN
                                </span>
                                {isSelf && (
                                  <span className="badge badge-self">CURRENT SESSION</span>
                                )}
                                {u.kycVerified && (
                                  <span
                                    className="badge badge-kyc"
                                    style={{ display: "inline-flex", alignItems: "center", gap: 3 }}
                                  >
                                    <BadgeCheck size={12} /> KYC
                                  </span>
                                )}
                              </div>
                              <small className="muted-text" style={{ display: "block", marginTop: 2 }}>
                                {u.phone || "-"} {u.referralCode ? `• ${u.referralCode}` : ""}
                              </small>
                            </div>
                          </div>

                          <div>
                            {u.isSuspended ? (
                              <span className="badge badge-suspended">បានផ្អាក</span>
                            ) : (
                              <span className="badge badge-active">សកម្ម (Active)</span>
                            )}
                          </div>
                        </div>

                        <div className="admin-metrics-row">
                          <div>
                            <div style={{ fontSize: 11, color: "#64748b", fontWeight: 600 }}>
                              USD • {u.accountNumber || "-"}
                            </div>
                            <div style={{ fontSize: 16, fontWeight: 800, color: "#16a34a" }}>
                              ${Number(u.balance || 0).toFixed(2)}
                            </div>
                          </div>
                          <div>
                            <div style={{ fontSize: 11, color: "#64748b", fontWeight: 600 }}>
                              KHR • {u.accountNumberKhr || "-"}
                            </div>
                            <div style={{ fontSize: 16, fontWeight: 800, color: "#0284c7" }}>
                              {formatKhr(u.balanceKhr)}
                            </div>
                          </div>
                        </div>

                        <div style={{ display: "flex", gap: 8, flexWrap: "wrap", justifyContent: "space-between", alignItems: "center" }}>
                          <span className="muted-text" style={{ fontSize: 11.5, fontWeight: 600 }}>
                            Protected Staff Account • No Self-Deposit
                          </span>
                          <button
                            className="btn btn-outline"
                            style={{ padding: "6px 12px", fontSize: 12 }}
                            onClick={() => openCustomerDetail(u)}
                          >
                            <Eye size={14} />
                            លម្អិត & សុវត្ថិភាព
                          </button>
                        </div>
                      </div>
                    );
                  })}
                </div>
              </div>
            )}

            <div className="filter-chips-row">
              {[
                { id: "ALL", label: `ទាំងអស់ (${userFilterCounts.all})` },
                { id: "UNVERIFIED", label: `មិនទាន់ KYC (${userFilterCounts.unverified})` },
                { id: "VERIFIED", label: `KYC រួច (${userFilterCounts.verified})` },
                { id: "FROZEN", label: `កាតបង្កក (${userFilterCounts.frozen})` },
                { id: "SUSPENDED", label: `បានផ្អាក (${userFilterCounts.suspended})` },
              ].map((chip) => (
                <button
                  key={chip.id}
                  type="button"
                  className={`chip-btn ${userStatusFilter === chip.id ? "active" : ""}`}
                  onClick={() => setUserStatusFilter(chip.id)}
                >
                  {chip.label}
                </button>
              ))}
            </div>

            <div className="table-wrap">
              <table>
                <thead>
                  <tr>
                    <th style={{ width: 52 }}>ល.រ</th>
                    <th>ឈ្មោះអតិថិជន ({customerUsers.length})</th>
                    <th>លេខគណនី USD / KHR</th>
                    <th>សមតុល្យ USD</th>
                    <th>សមតុល្យ KHR</th>
                    <th>ស្ថានភាពគណនី / កាត</th>
                    <th>សកម្មភាព</th>
                  </tr>
                </thead>
                <tbody>
                  {customerUsers.map((u, idx) => (
                    <tr key={u.id}>
                      <td className="muted-text" style={{ fontWeight: 700 }}>{idx + 1}</td>
                      <td>
                        <div style={{ display: "flex", alignItems: "center", gap: 6, flexWrap: "wrap" }}>
                          <button
                            type="button"
                            className="user-link"
                            onClick={() => openCustomerDetail(u)}
                          >
                            {u.fullName || "-"}
                          </button>
                          {u.role === "admin" && (
                            <span className="badge badge-admin">ADMIN</span>
                          )}
                          {u.kycVerified && (
                            <span
                              className="badge badge-kyc"
                              style={{ display: "inline-flex", alignItems: "center", gap: 3 }}
                            >
                              <BadgeCheck size={12} /> KYC
                            </span>
                          )}
                          {u.isSuspended && (
                            <span className="badge badge-suspended">បានផ្អាក</span>
                          )}
                        </div>
                        <small className="muted-text">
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
                      <td style={{ fontWeight: 700, color: "#16a34a" }}>
                        ${Number(u.balance || 0).toFixed(2)}
                      </td>
                      <td style={{ fontWeight: 700, color: "#0284c7" }}>
                        {formatKhr(u.balanceKhr)}
                      </td>
                      <td>
                        <div style={{ display: "flex", flexDirection: "column", gap: 4, alignItems: "flex-start" }}>
                          {u.isSuspended ? (
                            <span className="badge badge-suspended">គណនីត្រូវបានផ្អាក</span>
                          ) : (
                            <span className="badge badge-active">គណនីដំណើរការ</span>
                          )}
                          {u.virtualCardFrozen && (
                            <span className="badge badge-frozen">កាតកំពុងបង្កក</span>
                          )}
                        </div>
                      </td>
                      <td>
                        <div style={{ display: "flex", gap: 6, flexWrap: "wrap" }}>
                          <button
                            className="btn btn-outline"
                            style={{ padding: "6px 10px", fontSize: 12 }}
                            onClick={() => openCustomerDetail(u)}
                          >
                            <Eye size={14} />
                            លម្អិត
                          </button>
                          {!u.kycVerified && (
                            <button
                              className="btn btn-primary"
                              style={{ padding: "6px 10px", fontSize: 12 }}
                              onClick={() => handleToggleKycVerified(u)}
                              title="បញ្ជាក់ KYC Verified ១ ចុច"
                            >
                              <BadgeCheck size={14} />
                              Verify KYC
                            </button>
                          )}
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

        {/* PAGE 5: ANNOUNCEMENTS PUBLISHER */}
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
                      <th style={{ width: 52 }}>ល.រ</th>
                      <th>ប្រភេទ</th>
                      <th>ចំណងជើង</th>
                      <th>ខ្លឹមសារ</th>
                      <th>ថ្ងៃបង្ហោះ</th>
                      <th>លុប</th>
                    </tr>
                  </thead>
                  <tbody>
                    {announcements.map((item, idx) => (
                      <tr key={item.id}>
                        <td className="muted-text" style={{ fontWeight: 700 }}>{idx + 1}</td>
                        <td>
                          <span className="badge badge-usd">{item.tag}</span>
                        </td>
                        <td style={{ fontWeight: 700 }}>{item.titleKm}</td>
                        <td className="muted-text" style={{ maxWidth: 380 }}>
                          {item.bodyKm}
                        </td>
                        <td className="muted-text" style={{ fontSize: 12.5 }}>
                          {formatDate(item.createdAt)}
                        </td>
                        <td>
                          <button
                            className="btn btn-danger"
                            style={{ padding: "6px 10px" }}
                            onClick={() => handleDeleteAnnouncement(item)}
                          >
                            <Trash2 size={14} />
                          </button>
                        </td>
                      </tr>
                    ))}
                    {announcements.length === 0 && (
                      <tr>
                        <td
                          colSpan={6}
                          className="muted-text"
                          style={{ textAlign: "center", padding: 24 }}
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

        {/* PAGE 6: ADMIN AUDIT LOGS */}
        {activeTab === "audit" && (
          <div className="panel">
            <div className="panel-header">
              <h2 className="panel-title">
                <ClipboardList size={18} color="#005b96" />
                កំណត់ត្រាសកម្មភាព Admin ({filteredAuditLogs.length})
              </h2>

              <div style={{ display: "flex", gap: 8, flexWrap: "wrap", alignItems: "center" }}>
                <select
                  className="select"
                  style={{ width: "auto", minWidth: 195 }}
                  value={auditActionFilter}
                  onChange={(e) => setAuditActionFilter(e.target.value)}
                >
                  <option value="ALL">គ្រប់សកម្មភាព</option>
                  {Object.entries(AUDIT_ACTION_META).map(([key, meta]) => (
                    <option key={key} value={key}>
                      {meta.label}
                    </option>
                  ))}
                </select>

                <div style={{ minWidth: 220 }}>
                  <input
                    className="input"
                    placeholder="ស្វែងរក Admin, អតិថិជន ឬព័ត៌មាន..."
                    value={auditSearch}
                    onChange={(e) => setAuditSearch(e.target.value)}
                  />
                </div>

                <button
                  type="button"
                  className="btn btn-success"
                  onClick={handleExportAuditLogsExcel}
                  disabled={filteredAuditLogs.length === 0}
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
                    <th style={{ width: 52 }}>ល.រ</th>
                    <th>អ្នកគ្រប់គ្រង (Admin)</th>
                    <th>ប្រភេទសកម្មភាព</th>
                    <th>អតិថិជន / គោលដៅ</th>
                    <th>ព័ត៌មានលម្អិត</th>
                    <th>ថ្ងៃម៉ោង</th>
                  </tr>
                </thead>
                <tbody>
                  {filteredAuditLogs.map((log, idx) => {
                    const meta = AUDIT_ACTION_META[log.action] || {
                      label: log.action || "-",
                      badgeClass: "badge-usd",
                    };
                    return (
                      <tr key={log.id}>
                        <td className="muted-text" style={{ fontWeight: 700 }}>{idx + 1}</td>
                        <td>
                          <div style={{ fontWeight: 700 }}>{log.adminName || "Admin"}</div>
                          <small className="muted-text">{log.adminEmail || ""}</small>
                        </td>
                        <td>
                          <span className={`badge ${meta.badgeClass}`}>{meta.label}</span>
                        </td>
                        <td style={{ fontWeight: 600 }}>{log.targetName || "-"}</td>
                        <td className="muted-text" style={{ maxWidth: 360 }}>
                          {log.details || "-"}
                        </td>
                        <td className="muted-text" style={{ fontSize: 12.5 }}>
                          {formatDate(log.timestamp)}
                        </td>
                      </tr>
                    );
                  })}
                  {filteredAuditLogs.length === 0 && (
                    <tr>
                      <td
                        colSpan={6}
                        className="muted-text"
                        style={{ textAlign: "center", padding: 28 }}
                      >
                        មិនទាន់មានកំណត់ត្រាសកម្មភាព Admin នៅឡើយទេ
                      </td>
                    </tr>
                  )}
                </tbody>
              </table>
            </div>
          </div>
        )}

        {/* PAGE 7: FX RATE & BANK SETTINGS (Firestore: settings/bank_config) */}
        {activeTab === "settings" && (
          <form className="panel" onSubmit={handleSaveBankConfig}>
            <div className="panel-header">
              <div>
                <h2 className="panel-title">
                  <Settings size={18} color="#005b96" />
                  ការកំណត់អត្រាប្តូរប្រាក់ និងប្រព័ន្ធធនាគារ (Firestore: settings/bank_config)
                </h2>
                <small className="muted-text">
                  Flutter App អាចទាញយកតម្លៃទាំងនេះពេលជាក់ស្តែងសម្រាប់អេក្រង់ប្តូរប្រាក់ និងប្រាក់បញ្ញើមានកាលកំណត់
                </small>
              </div>
              {configMeta.updatedAt && (
                <span className="badge badge-usd">
                  កែចុងក្រោយ៖ {formatDate(configMeta.updatedAt)} ({configMeta.updatedBy || "Admin"})
                </span>
              )}
            </div>

            <div className="settings-section">
              <h3 className="settings-heading">១. អត្រាប្តូរប្រាក់ (FX Rate — USD ↔ KHR)</h3>
              <div className="form-grid">
                <div>
                  <label className="label">អត្រាទិញចូល (Buy USD — ៛ / 1 USD)</label>
                  <input
                    className="input"
                    type="number"
                    step="1"
                    value={bankConfig.usdToKhrBuy}
                    onChange={(e) =>
                      setBankConfig({ ...bankConfig, usdToKhrBuy: e.target.value })
                    }
                    required
                  />
                  <small className="muted-text">
                    ពេលអតិថិជនប្តូរ USD → KHR (ឧ. $1 = {bankConfig.usdToKhrBuy} ៛)
                  </small>
                </div>

                <div>
                  <label className="label">អត្រាលក់ចេញ (Sell USD — ៛ / 1 USD)</label>
                  <input
                    className="input"
                    type="number"
                    step="1"
                    value={bankConfig.usdToKhrSell}
                    onChange={(e) =>
                      setBankConfig({ ...bankConfig, usdToKhrSell: e.target.value })
                    }
                    required
                  />
                  <small className="muted-text">
                    ពេលអតិថិជនប្តូរ KHR → USD (ឧ. {bankConfig.usdToKhrSell} ៛ = $1)
                  </small>
                </div>
              </div>
            </div>

            <div className="settings-section">
              <h3 className="settings-heading">២. អត្រាការប្រាក់ប្រាក់បញ្ញើមានកាលកំណត់ (Fixed Deposit %/ឆ្នាំ)</h3>
              <div className="form-grid">
                <div>
                  <label className="label">រយៈពេល ៣ ខែ (%/ឆ្នាំ)</label>
                  <input
                    className="input"
                    type="number"
                    step="0.1"
                    value={bankConfig.fdRate3m}
                    onChange={(e) =>
                      setBankConfig({ ...bankConfig, fdRate3m: e.target.value })
                    }
                    required
                  />
                </div>
                <div>
                  <label className="label">រយៈពេល ៦ ខែ (%/ឆ្នាំ)</label>
                  <input
                    className="input"
                    type="number"
                    step="0.1"
                    value={bankConfig.fdRate6m}
                    onChange={(e) =>
                      setBankConfig({ ...bankConfig, fdRate6m: e.target.value })
                    }
                    required
                  />
                </div>
                <div>
                  <label className="label">រយៈពេល ១២ ខែ (%/ឆ្នាំ)</label>
                  <input
                    className="input"
                    type="number"
                    step="0.1"
                    value={bankConfig.fdRate12m}
                    onChange={(e) =>
                      setBankConfig({ ...bankConfig, fdRate12m: e.target.value })
                    }
                    required
                  />
                </div>
              </div>
            </div>

            <div className="settings-section">
              <h3 className="settings-heading">៣. ការគ្រប់គ្រងប្រព័ន្ធទូទៅ</h3>
              <div className="form-grid">
                <div>
                  <label className="label">កម្រិតផ្ទេរប្រចាំថ្ងៃលំនាំដើម (Default Daily Limit — USD)</label>
                  <input
                    className="input"
                    type="number"
                    step="10"
                    value={bankConfig.defaultDailyLimitUsd}
                    onChange={(e) =>
                      setBankConfig({
                        ...bankConfig,
                        defaultDailyLimitUsd: e.target.value,
                      })
                    }
                    required
                  />
                </div>

                <div style={{ display: "flex", alignItems: "center", paddingTop: 18 }}>
                  <label
                    style={{
                      display: "inline-flex",
                      alignItems: "center",
                      gap: 10,
                      cursor: "pointer",
                      fontWeight: 700,
                    }}
                  >
                    <input
                      type="checkbox"
                      checked={bankConfig.maintenanceMode}
                      onChange={(e) =>
                        setBankConfig({
                          ...bankConfig,
                          maintenanceMode: e.target.checked,
                        })
                      }
                      style={{ width: 18, height: 18, accentColor: "#dc2626" }}
                    />
                    បើករបៀបថែទាំប្រព័ន្ធ (Maintenance Mode)
                  </label>
                </div>
              </div>
            </div>

            <div style={{ display: "flex", justifyContent: "flex-end", marginTop: 18 }}>
              <button
                type="submit"
                className="btn btn-primary"
                disabled={isSavingConfig}
                style={{ padding: "10px 20px" }}
              >
                <Save size={16} />
                {isSavingConfig ? "កំពុងរក្សាទុក..." : "រក្សាទុកការកំណត់ទាំងអស់"}
              </button>
            </div>
          </form>
        )}
      </main>

      {/* CUSTOMER DETAIL, KYC, SUSPEND & DAILY LIMIT MODAL */}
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
                <div style={{ display: "flex", alignItems: "center", gap: 8, flexWrap: "wrap" }}>
                  <h3 style={{ fontSize: 18, fontWeight: 800 }}>
                    {selectedUser.fullName || "អតិថិជន My Bank"}
                  </h3>
                  {selectedUser.role === "admin" && (
                    <span className="badge badge-admin">ADMIN</span>
                  )}
                  {selectedUser.kycVerified && (
                    <span
                      className="badge badge-kyc"
                      style={{ display: "inline-flex", alignItems: "center", gap: 3 }}
                    >
                      <BadgeCheck size={12} /> KYC Verified
                    </span>
                  )}
                  {selectedUser.isSuspended && (
                    <span className="badge badge-suspended">គណនីបានផ្អាក</span>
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
                  <strong style={{ color: "#16a34a" }}>
                    ${Number(selectedUser.balance || 0).toFixed(2)}
                  </strong>
                </div>
                <div className="detail-box">
                  <small>សមតុល្យ KHR ({selectedUser.accountNumberKhr || "-"})</small>
                  <strong style={{ color: "#0284c7" }}>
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

              {String(selectedUser.role || "").toLowerCase() === "admin" ? (
                <div className="security-box">
                  <div style={{ fontWeight: 700, fontSize: 14, display: "flex", alignItems: "center", gap: 6 }}>
                    <ShieldCheck size={16} color="#4f46e5" />
                    គណនីអ្នកគ្រប់គ្រងប្រព័ន្ធ (Protected Admin Account)
                  </div>
                  <small className="muted-text" style={{ display: "block", marginTop: 4 }}>
                    តាមគោលការណ៍សុវត្ថិភាពធនាគារ គណនី Admin មិនអនុញ្ញាតឱ្យ Self-Deposit, Self-Withdraw ឬ Suspend ពី Web Portal ទេ។
                  </small>
                </div>
              ) : (
                <>
                  {/* Security, KYC & Suspend Controls */}
                  <div className="security-box">
                    <div
                      style={{
                        fontWeight: 700,
                        fontSize: 14,
                        marginBottom: 10,
                      }}
                    >
                      សកម្មភាពសុវត្ថិភាព KYC និងគ្រប់គ្រងគណនី
                    </div>
                    <div style={{ display: "flex", flexWrap: "wrap", gap: 8, alignItems: "center" }}>
                      <button
                        type="button"
                        className={`btn ${selectedUser.isSuspended ? "btn-success" : "btn-danger"
                          }`}
                        onClick={() => handleToggleSuspendAccount(selectedUser)}
                      >
                        {selectedUser.isSuspended ? (
                          <>
                            <CheckCircle2 size={15} /> បើកគណនីឡើងវិញ (Unsuspend)
                          </>
                        ) : (
                          <>
                            <Ban size={15} /> ផ្អាកគណនីទាំងមូល (Suspend)
                          </>
                        )}
                      </button>

                      <button
                        type="button"
                        className={`btn ${selectedUser.kycVerified ? "btn-outline" : "btn-success"
                          }`}
                        onClick={() => handleToggleKycVerified(selectedUser)}
                      >
                        <BadgeCheck size={15} />
                        {selectedUser.kycVerified
                          ? "ដកស្លាក KYC Verified"
                          : "បញ្ជាក់ KYC Verified"}
                      </button>

                      <button
                        type="button"
                        className="btn btn-warning"
                        onClick={() => handleResetPin(selectedUser)}
                      >
                        <KeyRound size={15} />
                        កំណត់ PIN ឡើងវិញ
                      </button>

                      <button
                        type="button"
                        className={`btn ${selectedUser.virtualCardFrozen ? "btn-primary" : "btn-outline"
                          }`}
                        onClick={() => toggleFreezeCard(selectedUser)}
                      >
                        {selectedUser.virtualCardFrozen ? (
                          <>
                            <Unlock size={15} /> បើកកាតវិញ
                          </>
                        ) : (
                          <>
                            <Snowflake size={15} /> បង្កកកាត
                          </>
                        )}
                      </button>
                    </div>
                  </div>

                  {/* Edit Daily Transfer Limit */}
                  <form className="limit-box" onSubmit={handleUpdateDailyLimit}>
                    <div style={{ fontWeight: 700, fontSize: 14, marginBottom: 10 }}>
                      កែប្រែកម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ (Daily Transfer Limit — USD)
                    </div>
                    <div style={{ display: "flex", gap: 10, flexWrap: "wrap", alignItems: "center" }}>
                      <div style={{ flex: "1 1 200px" }}>
                        <input
                          className="input"
                          type="number"
                          step="1"
                          min="0"
                          placeholder="ឧ. 1000 (ដាក់ 0 = គ្មានកំណត់)"
                          value={dailyLimitInput}
                          onChange={(e) => setDailyLimitInput(e.target.value)}
                        />
                      </div>
                      <button
                        type="submit"
                        className="btn btn-primary"
                        disabled={isSavingLimit}
                      >
                        <Save size={15} />
                        {isSavingLimit ? "កំពុងរក្សាទុក..." : "រក្សាទុកកម្រិតប្រចាំថ្ងៃ"}
                      </button>
                      <small className="muted-text">ដាក់លេខ 0 ដើម្បីដកកម្រិតប្រចាំថ្ងៃ</small>
                    </div>
                  </form>

                  {/* Admin Withdraw */}
                  <form className="withdraw-box" onSubmit={handleAdminWithdraw}>
                    <div
                      style={{
                        fontWeight: 700,
                        fontSize: 14,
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
                </>
              )}

              {/* Login History */}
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
                  <Smartphone size={16} color="#0284c7" />
                  ប្រវត្តិការចូលគណនី (Login History — 15 លើកចុងក្រោយ)
                </div>

                {loadingLogins ? (
                  <p className="muted-text" style={{ fontSize: 13 }}>
                    កំពុងទាញយកប្រវត្តិ...
                  </p>
                ) : selectedUserLogins.length === 0 ? (
                  <div className="empty-box">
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
                            <div style={{ fontWeight: 700 }}>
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
                            <small className="muted-text">
                              {actionText}
                              {item.osVersion ? ` • ${item.osVersion}` : ""}
                            </small>
                          </div>
                          <div className="muted-text" style={{ fontSize: 12.5, fontWeight: 600 }}>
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

      {/* CUSTOM IN-APP CONFIRMATION / NOTICE MODAL (Kantumruy Pro font) */}
      {dialogState && (
        <div
          className="modal-backdrop"
          style={{ zIndex: 9999 }}
          onClick={(e) => {
            if (e.target === e.currentTarget && !isDialogBusy) {
              setDialogState(null);
            }
          }}
        >
          <div className="confirm-dialog-card">
            <div className="confirm-dialog-body">
              <div
                className="confirm-dialog-icon"
                style={{
                  background:
                    dialogState.tone === "danger"
                      ? "#fee2e2"
                      : dialogState.tone === "success"
                        ? "#dcfce7"
                        : "#fef3c7",
                  color:
                    dialogState.tone === "danger"
                      ? "#dc2626"
                      : dialogState.tone === "success"
                        ? "#16a34a"
                        : "#d97706",
                }}
              >
                {dialogState.tone === "success" ? (
                  <CheckCircle2 size={22} />
                ) : (
                  <AlertTriangle size={22} />
                )}
              </div>
              <div style={{ flex: 1 }}>
                <h3 style={{ fontSize: 16.5, fontWeight: 700, marginBottom: 6 }}>
                  {dialogState.title}
                </h3>
                <p className="muted-text" style={{ fontSize: 13.5, lineHeight: 1.7 }}>
                  {dialogState.message}
                </p>
              </div>
            </div>
            <div className="confirm-dialog-actions">
              {dialogState.mode === "confirm" && (
                <button
                  type="button"
                  className="btn btn-outline"
                  disabled={isDialogBusy}
                  onClick={() => setDialogState(null)}
                >
                  បោះបង់
                </button>
              )}
              <button
                type="button"
                className={`btn ${
                  dialogState.tone === "danger"
                    ? "btn-danger"
                    : dialogState.tone === "success"
                      ? "btn-success"
                      : "btn-primary"
                }`}
                disabled={isDialogBusy}
                onClick={async () => {
                  if (dialogState.mode !== "confirm" || !dialogState.onConfirm) {
                    setDialogState(null);
                    return;
                  }
                  setIsDialogBusy(true);
                  try {
                    await dialogState.onConfirm();
                    setDialogState(null);
                  } catch (err) {
                    setDialogState({
                      mode: "alert",
                      title: "មានបញ្ហាកើតឡើង",
                      message: err?.message || "ប្រតិបត្តិការបរាជ័យ",
                      tone: "danger",
                      confirmLabel: "យល់ព្រម",
                    });
                  } finally {
                    setIsDialogBusy(false);
                  }
                }}
              >
                {isDialogBusy ? "កំពុងដំណើរការ..." : dialogState.confirmLabel}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}