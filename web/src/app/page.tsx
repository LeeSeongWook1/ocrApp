"use client";

import {
  ArrowDownToLine,
  Building2,
  CalendarDays,
  ChevronDown,
  FileCheck2,
  FileSpreadsheet,
  Filter,
  LayoutDashboard,
  LogOut,
  Menu,
  Pencil,
  ReceiptText,
  Search,
  Settings,
  ShieldCheck,
  LogIn,
  Users,
  X,
} from "lucide-react";
import type { User } from "@supabase/supabase-js";
import { useEffect, useMemo, useState } from "react";
import { createClient } from "@/lib/supabase/client";

type Receipt = {
  id: string;
  merchant: string;
  businessNumber: string;
  paidAt: string;
  owner: string;
  amount: number;
  category: string;
  status: "확인 완료" | "검토 필요";
  image: string;
};

type Organization = { id: string; name: string; role: string };

const initialReceipts: Receipt[] = [
  {
    id: "RCP-20260728-0042",
    merchant: "오후식당 판교점",
    businessNumber: "129-86-48210",
    paidAt: "2026-07-28 12:42",
    owner: "이성욱",
    amount: 48500,
    category: "식비",
    status: "확인 완료",
    image:
      "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='72' height='88'%3E%3Crect width='72' height='88' rx='5' fill='%23f1ede3'/%3E%3Cpath d='M13 18h46M13 26h34M13 40h46M13 48h40M13 62h46M13 70h23' stroke='%23998f7d' stroke-width='2'/%3E%3C/svg%3E",
  },
  {
    id: "RCP-20260727-0038",
    merchant: "주식회사 코리아오피스",
    businessNumber: "214-87-90123",
    paidAt: "2026-07-27 16:18",
    owner: "김민지",
    amount: 127000,
    category: "소모품",
    status: "확인 완료",
    image:
      "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='72' height='88'%3E%3Crect width='72' height='88' rx='5' fill='%23eef1f4'/%3E%3Cpath d='M13 18h46M13 26h30M13 40h46M13 48h44M13 62h46M13 70h28' stroke='%23858f9a' stroke-width='2'/%3E%3C/svg%3E",
  },
  {
    id: "RCP-20260726-0031",
    merchant: "서울역 주차장",
    businessNumber: "101-85-33217",
    paidAt: "2026-07-26 19:07",
    owner: "박준호",
    amount: 18000,
    category: "교통비",
    status: "검토 필요",
    image:
      "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='72' height='88'%3E%3Crect width='72' height='88' rx='5' fill='%23f3eee9'/%3E%3Cpath d='M13 18h46M13 26h38M13 40h46M13 48h36M13 62h46M13 70h19' stroke='%23a08e80' stroke-width='2'/%3E%3C/svg%3E",
  },
  {
    id: "RCP-20260725-0026",
    merchant: "호텔 더 스테이",
    businessNumber: "220-81-77420",
    paidAt: "2026-07-25 09:30",
    owner: "이성욱",
    amount: 165000,
    category: "출장비",
    status: "확인 완료",
    image:
      "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='72' height='88'%3E%3Crect width='72' height='88' rx='5' fill='%23edf0eb'/%3E%3Cpath d='M13 18h46M13 26h31M13 40h46M13 48h42M13 62h46M13 70h26' stroke='%23858f82' stroke-width='2'/%3E%3C/svg%3E",
  },
];

const money = new Intl.NumberFormat("ko-KR");

export default function Home() {
  const [user, setUser] = useState<User | null>(null);
  const [authReady, setAuthReady] = useState(false);
  const [authError, setAuthError] = useState("");
  const [organization, setOrganization] = useState<Organization | null>(null);
  const [workspaceReady, setWorkspaceReady] = useState(false);
  const [query, setQuery] = useState("");
  const [status, setStatus] = useState("전체 상태");
  const [view, setView] = useState("영수증 내역");
  const [receipts, setReceipts] = useState(initialReceipts);
  const [fromDate, setFromDate] = useState("2026-07-01");
  const [toDate, setToDate] = useState("2026-07-28");
  const [showDetailFilter, setShowDetailFilter] = useState(false);
  const [ownerFilter, setOwnerFilter] = useState("");
  const [categoryFilter, setCategoryFilter] = useState("");
  const [minAmount, setMinAmount] = useState("");
  const [maxAmount, setMaxAmount] = useState("");
  const [exports, setExports] = useState<{ format: string; count: number; at: string }[]>([]);
  const [selected, setSelected] = useState<Receipt | null>(null);
  const [mobileNav, setMobileNav] = useState(false);
  const supabase = useMemo(() => createClient(), []);

  useEffect(() => {
    if (!supabase) {
      return;
    }

    supabase.auth.getUser().then(({ data }) => {
      setUser(data.user);
      setAuthReady(true);
      if (data.user) void loadWorkspace(data.user);
    });

    const {
      data: { subscription },
    } = supabase.auth.onAuthStateChange((_event, session) => {
      setUser(session?.user ?? null);
      setAuthReady(true);
      if (session?.user) void loadWorkspace(session.user);
    });

    return () => subscription.unsubscribe();
    // Supabase 클라이언트가 바뀔 때만 인증 구독을 다시 연결합니다.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [supabase]);

  async function loadWorkspace(currentUser: User) {
    if (!supabase) return;
    setWorkspaceReady(false);
    const { data: memberships } = await supabase
      .from("organization_members")
      .select("organization_id, role, organizations(id, name)")
      .eq("user_id", currentUser.id)
      .limit(1);
    const membership = memberships?.[0] as {
      role: string;
      organizations: { id: string; name: string } | { id: string; name: string }[] | null;
    } | undefined;
    const organizationData = Array.isArray(membership?.organizations)
      ? membership?.organizations[0]
      : membership?.organizations;

    if (!organizationData) {
      const defaultName =
        currentUser.user_metadata.full_name
          ? `${currentUser.user_metadata.full_name}의 영수증`
          : "내 영수증";
      const { error } = await supabase.rpc("create_organization", {
        organization_name: defaultName,
      });
      if (error) {
        setAuthError(error.message);
        setWorkspaceReady(true);
        return;
      }
      await loadWorkspace(currentUser);
      return;
    }

    setOrganization({ ...organizationData, role: membership?.role ?? "member" });
    const { data: rows } = await supabase
      .from("receipts")
      .select("*")
      .eq("organization_id", organizationData.id)
      .is("deleted_at", null)
      .order("paid_at", { ascending: false });
    const receiptIds = (rows ?? []).map((row) => row.id);
    const { data: imageRows } = receiptIds.length
      ? await supabase
          .from("receipt_images")
          .select("receipt_id, storage_path")
          .in("receipt_id", receiptIds)
          .eq("kind", "original")
      : { data: [] as { receipt_id: string; storage_path: string }[] };
    const imageByReceipt = new Map<string, string>();
    await Promise.all(
      (imageRows ?? []).map(async (image) => {
        const { data } = await supabase.storage
          .from("receipt-images")
          .createSignedUrl(image.storage_path, 60 * 60);
        if (data?.signedUrl) imageByReceipt.set(image.receipt_id, data.signedUrl);
      }),
    );
    setReceipts(
      (rows ?? []).map((row) => ({
        id: row.id,
        merchant: row.merchant_name,
        businessNumber: row.business_number ?? "",
        paidAt: new Date(row.paid_at).toISOString().slice(0, 16).replace("T", " "),
        owner: currentUser.user_metadata.full_name ?? currentUser.email ?? "",
        amount: Number(row.total),
        category: row.category ?? "미분류",
        status: row.status === "confirmed" ? "확인 완료" : "검토 필요",
        image: imageByReceipt.get(row.id) ?? initialReceipts[0].image,
      })),
    );
    setWorkspaceReady(true);
  }

  const signIn = async () => {
    if (!supabase) {
      setAuthError("Supabase 환경 변수가 설정되지 않았습니다.");
      return;
    }
    setAuthError("");
    const { error } = await supabase.auth.signInWithOAuth({
      provider: "google",
      options: { redirectTo: window.location.origin },
    });
    if (error) setAuthError(error.message);
  };

  const filtered = useMemo(
    () =>
      receipts.filter(
        (receipt) =>
          (status === "전체 상태" || receipt.status === status) &&
          receipt.paidAt.slice(0, 10) >= fromDate &&
          receipt.paidAt.slice(0, 10) <= toDate &&
          (!ownerFilter || receipt.owner === ownerFilter) &&
          (!categoryFilter || receipt.category === categoryFilter) &&
          (!minAmount || receipt.amount >= Number(minAmount)) &&
          (!maxAmount || receipt.amount <= Number(maxAmount)) &&
          `${receipt.merchant} ${receipt.businessNumber} ${receipt.owner}`
            .toLowerCase()
            .includes(query.toLowerCase()),
      ),
    [query, status, receipts, fromDate, toDate, ownerFilter, categoryFilter, minAmount, maxAmount],
  );

  if (supabase && !authReady) {
    return (
      <div className="grid min-h-screen place-items-center bg-[#f5f6f8] text-sm text-[#68736b]">
        로그인 상태를 확인하고 있습니다…
      </div>
    );
  }

  if (!user) {
    return (
      <main className="grid min-h-screen place-items-center bg-[#f5f6f8] p-6">
        <section className="w-full max-w-md rounded-3xl border border-[#e0e5e2] bg-white p-8 shadow-xl shadow-[#183d28]/5">
          <div className="grid size-12 place-items-center rounded-2xl bg-[#d9f99d] text-[#163623]">
            <ReceiptText size={25} strokeWidth={2.3} />
          </div>
          <h1 className="mt-6 text-2xl font-extrabold tracking-tight">ReceiptFlow</h1>
          <p className="mt-2 text-sm leading-6 text-[#6b756e]">
            회사 영수증을 안전하게 확인하고 내보내세요.
          </p>
          <button
            onClick={signIn}
            className="mt-7 flex h-12 w-full items-center justify-center gap-2 rounded-xl bg-[#183d28] font-bold text-white"
          >
            <LogIn size={18} />
            Google 계정으로 로그인
          </button>
          {authError && <p className="mt-3 text-sm text-red-600">{authError}</p>}
        </section>
      </main>
    );
  }

  if (!workspaceReady) {
    return <div className="grid min-h-screen place-items-center bg-[#f5f6f8] text-sm">회사 정보를 불러오는 중…</div>;
  }

  if (!organization) {
    return (
      <main className="grid min-h-screen place-items-center bg-[#f5f6f8] p-6">
        <section className="w-full max-w-md rounded-3xl border border-[#e0e5e2] bg-white p-8">
          <Building2 className="text-red-600" />
          <h1 className="mt-5 text-xl font-extrabold">영수증 공간을 준비하지 못했습니다</h1>
          {authError && <p className="mt-3 text-sm text-red-600">{authError}</p>}
          <button onClick={() => loadWorkspace(user)} className="mt-5 h-11 w-full rounded-xl bg-[#183d28] font-bold text-white">다시 시도</button>
        </section>
      </main>
    );
  }

  const download = (data: BlobPart, type: string, extension: string) => {
    const url = URL.createObjectURL(
      new Blob([data], { type }),
    );
    const anchor = document.createElement("a");
    anchor.href = url;
    anchor.download = `receipts-${fromDate}-${toDate}.${extension}`;
    anchor.click();
    URL.revokeObjectURL(url);
    setExports((items) => [
      { format: extension.toUpperCase(), count: filtered.length, at: new Date().toLocaleString("ko-KR") },
      ...items,
    ]);
  };

  const exportJson = () => {
    download(
      JSON.stringify(filtered, null, 2),
      "application/json;charset=utf-8",
      "json",
    );
  };

  const exportCsv = () => {
    const header = ["ID", "상호명", "사업자번호", "결제일시", "등록자", "금액", "분류", "상태"];
    const escape = (value: string | number) => `"${String(value).replaceAll('"', '""')}"`;
    const rows = filtered.map((r) =>
      [r.id, r.merchant, r.businessNumber, r.paidAt, r.owner, r.amount, r.category, r.status]
        .map(escape)
        .join(","),
    );
    download(`\uFEFF${[header.map(escape).join(","), ...rows].join("\r\n")}`, "text/csv;charset=utf-8", "csv");
  };

  const exportExcel = async () => {
    const ExcelJS = await import("exceljs");
    const workbook = new ExcelJS.Workbook();
    const sheet = workbook.addWorksheet("영수증");
    sheet.columns = [
      { header: "ID", key: "id", width: 24 },
      { header: "상호명", key: "merchant", width: 24 },
      { header: "사업자번호", key: "businessNumber", width: 16 },
      { header: "결제일시", key: "paidAt", width: 20 },
      { header: "등록자", key: "owner", width: 14 },
      { header: "금액", key: "amount", width: 14 },
      { header: "분류", key: "category", width: 12 },
      { header: "상태", key: "status", width: 12 },
    ];
    sheet.addRows(filtered);
    sheet.getRow(1).font = { bold: true };
    const buffer = await workbook.xlsx.writeBuffer();
    download(buffer, "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", "xlsx");
  };

  const saveReceipt = async (updated: Receipt) => {
    if (supabase && organization) {
      const { error } = await supabase
        .from("receipts")
        .update({
          merchant_name: updated.merchant,
          business_number: updated.businessNumber || null,
          paid_at: new Date(updated.paidAt.replace(" ", "T")).toISOString(),
          total: updated.amount,
          category: updated.category,
          status: updated.status === "확인 완료" ? "confirmed" : "review",
        })
        .eq("id", updated.id)
        .eq("organization_id", organization.id);
      if (error) {
        setAuthError(error.message);
        return;
      }
    }
    setReceipts((items) => items.map((item) => item.id === updated.id ? updated : item));
    setSelected(null);
  };

  return (
    <div className="min-h-screen bg-[#f5f6f8] text-[#17211b]">
      <aside
        className={`fixed inset-y-0 left-0 z-40 w-64 border-r border-[#e3e7e4] bg-[#102b1d] text-white transition-transform lg:translate-x-0 ${
          mobileNav ? "translate-x-0" : "-translate-x-full"
        }`}
      >
        <div className="flex h-20 items-center gap-3 border-b border-white/10 px-6">
          <div className="grid size-10 place-items-center rounded-xl bg-[#d9f99d] text-[#163623]">
            <ReceiptText size={22} strokeWidth={2.3} />
          </div>
          <div>
            <p className="text-lg font-bold tracking-tight">ReceiptFlow</p>
            <p className="text-xs text-white/55">회사 영수증 관리</p>
          </div>
        </div>
        <nav className="space-y-1 p-4 text-sm">
          <NavItem icon={<LayoutDashboard size={18} />} label="대시보드" active={view === "대시보드"} onClick={setView} />
          <NavItem icon={<ReceiptText size={18} />} label="영수증 내역" active={view === "영수증 내역"} onClick={setView} />
          <NavItem icon={<FileSpreadsheet size={18} />} label="내보내기 기록" active={view === "내보내기 기록"} onClick={setView} />
          <p className="px-3 pb-2 pt-7 text-[11px] font-semibold tracking-[.14em] text-white/40">
            ORGANIZATION
          </p>
          <NavItem icon={<Users size={18} />} label="구성원 관리" active={view === "구성원 관리"} onClick={setView} />
          <NavItem icon={<ShieldCheck size={18} />} label="권한 및 감사 기록" active={view === "권한 및 감사 기록"} onClick={setView} />
          <NavItem icon={<Settings size={18} />} label="설정" active={view === "설정"} onClick={setView} />
        </nav>
        <div className="absolute bottom-0 left-0 right-0 border-t border-white/10 p-4">
          <div className="flex items-center gap-3 rounded-xl bg-white/7 p-3">
            <div className="grid size-9 place-items-center rounded-full bg-[#d9f99d] font-bold text-[#163623]">
              이
            </div>
            <div className="min-w-0 flex-1">
              <p className="truncate text-sm font-semibold">
                {user.user_metadata.full_name ?? user.email}
              </p>
              <p className="truncate text-xs text-white/50">{user.email}</p>
            </div>
            <button
              onClick={() => supabase?.auth.signOut()}
              aria-label="로그아웃"
              className="rounded-lg p-1 text-white/50 hover:bg-white/10 hover:text-white"
            >
              <LogOut size={17} />
            </button>
          </div>
        </div>
      </aside>

      <div className="lg:pl-64">
        <header className="sticky top-0 z-30 flex h-20 items-center justify-between border-b border-[#e3e7e4] bg-white/90 px-5 backdrop-blur md:px-8">
          <div className="flex items-center gap-3">
            <button
              className="rounded-lg p-2 hover:bg-gray-100 lg:hidden"
              onClick={() => setMobileNav(!mobileNav)}
              aria-label="메뉴"
            >
              <Menu size={22} />
            </button>
            <div>
              <h1 className="text-lg font-bold md:text-xl">{view}</h1>
              <p className="hidden text-xs text-[#6b756e] sm:block">
                회사에서 등록한 모든 영수증을 확인하고 관리하세요
              </p>
            </div>
          </div>
          <div className="flex items-center gap-2 rounded-full border border-[#dfe4e1] bg-white py-1.5 pl-2 pr-3 text-sm">
            <Building2 size={16} className="text-[#407358]" />
            <span className="max-w-32 truncate font-semibold">{organization.name}</span>
            <ChevronDown size={14} />
          </div>
        </header>

        <main className="mx-auto max-w-[1500px] p-5 md:p-8">
          {view === "대시보드" && (
            <section className="mb-6 rounded-2xl border border-[#e0e5e2] bg-white p-6">
              <h2 className="text-xl font-extrabold">지출 현황</h2>
              <p className="mt-2 text-sm text-[#6b756e]">현재 필터 기간의 영수증 집계입니다.</p>
            </section>
          )}
          <section className="mb-6 grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard label="영수증" value={`${filtered.length}건`} hint={`${fromDate}부터 ${toDate}까지`} />
            <StatCard label="총 지출" value={`${money.format(filtered.reduce((sum, r) => sum + r.amount, 0))}원`} hint={filtered.length ? `평균 ${money.format(Math.round(filtered.reduce((sum, r) => sum + r.amount, 0) / filtered.length))}원` : "집계 없음"} />
            <StatCard label="검토 필요" value={`${filtered.filter((r) => r.status === "검토 필요").length}건`} hint="OCR 확인이 필요합니다" alert />
            <StatCard label="등록 구성원" value={`${new Set(filtered.map((r) => r.owner)).size}명`} hint="현재 목록 기준" />
          </section>

          {view === "내보내기 기록" ? (
            <ExportHistory items={exports} />
          ) : view !== "영수증 내역" && view !== "대시보드" ? (
            <EmptyFeature title={view} />
          ) : (
          <section className="overflow-hidden rounded-2xl border border-[#e0e5e2] bg-white shadow-[0_1px_3px_rgba(20,45,30,.04)]">
            <div className="border-b border-[#e6eae7] p-5">
              <div className="flex flex-col gap-3 xl:flex-row xl:items-center xl:justify-between">
                <div className="flex flex-1 flex-col gap-3 sm:flex-row">
                  <label className="relative block flex-1 xl:max-w-md">
                    <Search
                      size={18}
                      className="absolute left-3.5 top-1/2 -translate-y-1/2 text-[#7a847d]"
                    />
                    <input
                      value={query}
                      onChange={(event) => setQuery(event.target.value)}
                      placeholder="상호명, 사업자번호, 등록자 검색"
                      className="h-11 w-full rounded-xl border border-[#dce2de] bg-[#fafbfa] pl-10 pr-3 text-sm outline-none transition focus:border-[#43805d] focus:ring-3 focus:ring-[#43805d]/10"
                    />
                  </label>
                  <label className="flex h-11 items-center gap-2 rounded-xl border border-[#dce2de] px-3 text-sm font-semibold">
                    <CalendarDays size={17} />
                    <input type="date" value={fromDate} onChange={(e) => setFromDate(e.target.value)} className="w-32 outline-none" />
                    <span>—</span>
                    <input type="date" value={toDate} onChange={(e) => setToDate(e.target.value)} className="w-32 outline-none" />
                  </label>
                  <select
                    value={status}
                    onChange={(event) => setStatus(event.target.value)}
                    className="h-11 rounded-xl border border-[#dce2de] bg-white px-4 text-sm font-semibold outline-none"
                  >
                    <option>전체 상태</option>
                    <option>확인 완료</option>
                    <option>검토 필요</option>
                  </select>
                  <button onClick={() => setShowDetailFilter((open) => !open)} className="flex h-11 items-center justify-center gap-2 rounded-xl border border-[#dce2de] px-4 text-sm font-semibold">
                    <Filter size={17} />
                    상세 필터
                  </button>
                </div>
                <div className="flex gap-2">
                  <button
                    onClick={exportJson}
                    className="flex h-11 flex-1 items-center justify-center gap-2 rounded-xl border border-[#cfd8d2] px-4 text-sm font-semibold xl:flex-none"
                  >
                    <ArrowDownToLine size={17} />
                    JSON
                  </button>
                  <button onClick={exportCsv} className="flex h-11 flex-1 items-center justify-center gap-2 rounded-xl border border-[#cfd8d2] px-4 text-sm font-semibold xl:flex-none">
                    CSV
                  </button>
                  <button onClick={exportExcel} className="flex h-11 flex-1 items-center justify-center gap-2 rounded-xl bg-[#183d28] px-4 text-sm font-semibold text-white xl:flex-none">
                    <FileSpreadsheet size={17} />
                    Excel
                  </button>
                </div>
              </div>
              {showDetailFilter && (
                <div className="mt-4 grid gap-3 rounded-xl bg-[#f5f7f5] p-4 sm:grid-cols-2 lg:grid-cols-5">
                  <select value={ownerFilter} onChange={(e) => setOwnerFilter(e.target.value)} className="h-10 rounded-lg border border-[#dce2de] bg-white px-3 text-sm">
                    <option value="">모든 등록자</option>
                    {[...new Set(receipts.map((r) => r.owner))].map((owner) => <option key={owner}>{owner}</option>)}
                  </select>
                  <select value={categoryFilter} onChange={(e) => setCategoryFilter(e.target.value)} className="h-10 rounded-lg border border-[#dce2de] bg-white px-3 text-sm">
                    <option value="">모든 분류</option>
                    {[...new Set(receipts.map((r) => r.category))].map((category) => <option key={category}>{category}</option>)}
                  </select>
                  <input type="number" value={minAmount} onChange={(e) => setMinAmount(e.target.value)} placeholder="최소 금액" className="h-10 rounded-lg border border-[#dce2de] bg-white px-3 text-sm" />
                  <input type="number" value={maxAmount} onChange={(e) => setMaxAmount(e.target.value)} placeholder="최대 금액" className="h-10 rounded-lg border border-[#dce2de] bg-white px-3 text-sm" />
                  <button onClick={() => { setOwnerFilter(""); setCategoryFilter(""); setMinAmount(""); setMaxAmount(""); }} className="h-10 rounded-lg border border-[#cfd8d2] bg-white text-sm font-bold">필터 초기화</button>
                </div>
              )}
            </div>

            <div className="overflow-x-auto">
              <table className="w-full min-w-[1000px] border-collapse text-left">
                <thead>
                  <tr className="border-b border-[#e9ecea] bg-[#fafbfa] text-xs font-semibold text-[#68736b]">
                    <th className="px-5 py-3.5">영수증</th>
                    <th className="px-4 py-3.5">결제 정보</th>
                    <th className="px-4 py-3.5">사업자번호</th>
                    <th className="px-4 py-3.5">등록자</th>
                    <th className="px-4 py-3.5">분류</th>
                    <th className="px-4 py-3.5 text-right">금액</th>
                    <th className="px-4 py-3.5">상태</th>
                    <th className="px-5 py-3.5 text-center">관리</th>
                  </tr>
                </thead>
                <tbody>
                  {filtered.map((receipt) => (
                    <tr
                      key={receipt.id}
                      className="border-b border-[#edf0ee] text-sm transition last:border-0 hover:bg-[#fbfcfb]"
                    >
                      <td className="px-5 py-4">
                        <button
                          onClick={() => setSelected(receipt)}
                          className="group relative block h-[70px] w-[56px] overflow-hidden rounded-lg border border-[#dce1de] bg-[#f3f1eb] shadow-sm"
                        >
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img src={receipt.image} alt="" className="h-full w-full object-cover" />
                          <span className="absolute inset-0 grid place-items-center bg-black/0 text-[10px] text-transparent transition group-hover:bg-black/35 group-hover:text-white">
                            크게 보기
                          </span>
                        </button>
                      </td>
                      <td className="px-4 py-4">
                        <button onClick={() => setSelected(receipt)} className="text-left">
                          <p className="font-bold text-[#1d2921]">{receipt.merchant}</p>
                          <p className="mt-1 text-xs text-[#7a847d]">{receipt.paidAt}</p>
                          <p className="mt-1 text-[11px] text-[#98a099]">{receipt.id}</p>
                        </button>
                      </td>
                      <td className="px-4 py-4 font-mono text-xs text-[#4e5b52]">
                        {receipt.businessNumber}
                      </td>
                      <td className="px-4 py-4">{receipt.owner}</td>
                      <td className="px-4 py-4">
                        <span className="rounded-lg bg-[#eef3ef] px-2.5 py-1.5 text-xs font-semibold text-[#496050]">
                          {receipt.category}
                        </span>
                      </td>
                      <td className="px-4 py-4 text-right font-bold">
                        {money.format(receipt.amount)}원
                      </td>
                      <td className="px-4 py-4">
                        <Status status={receipt.status} />
                      </td>
                      <td className="px-5 py-4 text-center">
                        <button
                          onClick={() => setSelected(receipt)}
                          className="inline-flex items-center gap-1.5 rounded-lg border border-[#dce2de] px-3 py-2 text-xs font-bold hover:bg-[#f2f6f3]"
                        >
                          <Pencil size={14} /> 수정
                        </button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
              {filtered.length === 0 && (
                <div className="py-20 text-center text-sm text-[#7a847d]">
                  조건에 맞는 영수증이 없습니다.
                </div>
              )}
            </div>
            <div className="flex items-center justify-between border-t border-[#e6eae7] px-5 py-4 text-xs text-[#6c776f]">
              <span>총 {filtered.length}건 표시</span>
              <span>데모 데이터 · Supabase 연결 전</span>
            </div>
          </section>
          )}
        </main>
      </div>

      {selected && (
        <ReceiptDrawer
          receipt={selected}
          onClose={() => setSelected(null)}
          onSave={saveReceipt}
        />
      )}
      {mobileNav && (
        <button
          aria-label="메뉴 닫기"
          onClick={() => setMobileNav(false)}
          className="fixed inset-0 z-30 bg-black/30 lg:hidden"
        />
      )}
    </div>
  );
}

function NavItem({
  icon,
  label,
  active,
  onClick,
}: {
  icon: React.ReactNode;
  label: string;
  active?: boolean;
  onClick: (label: string) => void;
}) {
  return (
    <button
      onClick={() => onClick(label)}
      className={`flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-left transition ${
        active ? "bg-[#d9f99d] font-bold text-[#173522]" : "text-white/70 hover:bg-white/8"
      }`}
    >
      {icon}
      {label}
    </button>
  );
}

function StatCard({
  label,
  value,
  hint,
  alert,
}: {
  label: string;
  value: string;
  hint: string;
  alert?: boolean;
}) {
  return (
    <div className="rounded-2xl border border-[#e0e5e2] bg-white p-5">
      <p className="text-xs font-semibold text-[#738078]">{label}</p>
      <p className="mt-2 text-2xl font-extrabold tracking-tight">{value}</p>
      <p className={`mt-2 text-xs ${alert ? "font-semibold text-[#b86432]" : "text-[#879088]"}`}>
        {hint}
      </p>
    </div>
  );
}

function Status({ status }: { status: Receipt["status"] }) {
  const review = status === "검토 필요";
  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full px-2.5 py-1.5 text-xs font-bold ${
        review ? "bg-[#fff1e8] text-[#a65325]" : "bg-[#e9f7ee] text-[#267044]"
      }`}
    >
      <span className={`size-1.5 rounded-full ${review ? "bg-[#d8753e]" : "bg-[#3b9a5f]"}`} />
      {status}
    </span>
  );
}

function ReceiptDrawer({
  receipt,
  onClose,
  onSave,
}: {
  receipt: Receipt;
  onClose: () => void;
  onSave: (receipt: Receipt) => void;
}) {
  const [draft, setDraft] = useState(receipt);
  const field = (key: keyof Receipt, value: string | number) =>
    setDraft((current) => ({ ...current, [key]: value }));

  return (
    <>
      <button
        aria-label="상세 닫기"
        onClick={onClose}
        className="fixed inset-0 z-40 bg-[#0b1c12]/35 backdrop-blur-[2px]"
      />
      <aside className="fixed inset-y-0 right-0 z-50 w-full max-w-xl overflow-y-auto bg-white shadow-2xl">
        <div className="sticky top-0 flex h-20 items-center justify-between border-b border-[#e2e7e3] bg-white/95 px-6 backdrop-blur">
          <div>
            <p className="text-xs font-semibold text-[#718078]">영수증 상세</p>
            <h2 className="mt-1 font-bold">{receipt.merchant}</h2>
          </div>
          <button onClick={onClose} className="rounded-lg p-2 hover:bg-gray-100">
            <X size={21} />
          </button>
        </div>
        <div className="space-y-6 p-6">
          <div className="grid place-items-center rounded-2xl bg-[#f3f5f3] py-8">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img
              src={receipt.image}
              alt={`${receipt.merchant} 영수증`}
              className="h-72 w-56 rounded-lg object-cover shadow-md"
            />
          </div>
          <div className="grid grid-cols-2 gap-4">
            <EditField label="상호명" value={draft.merchant} onChange={(v) => field("merchant", v)} />
            <EditField label="결제일시" value={draft.paidAt} onChange={(v) => field("paidAt", v)} />
            <EditField label="합계금액" type="number" value={draft.amount} onChange={(v) => field("amount", Number(v))} />
            <EditField label="사업자등록번호" value={draft.businessNumber} onChange={(v) => field("businessNumber", v)} />
            <EditField label="등록자" value={draft.owner} onChange={(v) => field("owner", v)} />
            <EditField label="비용 분류" value={draft.category} onChange={(v) => field("category", v)} />
            <label className="rounded-xl border border-[#e3e8e5] p-4">
              <span className="text-[11px] font-semibold text-[#7d8881]">검토 상태</span>
              <select value={draft.status} onChange={(e) => field("status", e.target.value)} className="mt-1.5 block w-full bg-white text-sm font-bold outline-none">
                <option>확인 완료</option>
                <option>검토 필요</option>
              </select>
            </label>
          </div>
          <div className="rounded-xl border border-[#dde4df] bg-[#fafcfa] p-4 text-sm text-[#56635a]">
            <div className="flex items-center gap-2 font-bold text-[#253a2c]">
              <FileCheck2 size={17} /> OCR 확인 정보
            </div>
            <p className="mt-2 leading-6">
              필드 인식 신뢰도 94% · 금액 합계 검증 완료 · 원본 사진과 데이터가 함께
              저장됩니다.
            </p>
          </div>
          <div className="flex gap-3">
            <a
              href={receipt.image}
              target="_blank"
              rel="noreferrer"
              className="grid h-12 flex-1 place-items-center rounded-xl border border-[#d8dfda] font-bold"
            >
              원본 다운로드
            </a>
            <button onClick={() => onSave(draft)} className="h-12 flex-1 rounded-xl bg-[#183d28] font-bold text-white">
              수정 내용 저장
            </button>
          </div>
        </div>
      </aside>
    </>
  );
}

function EditField({
  label,
  value,
  onChange,
  type = "text",
}: {
  label: string;
  value: string | number;
  onChange: (value: string) => void;
  type?: string;
}) {
  return (
    <label className="rounded-xl border border-[#e3e8e5] p-4">
      <span className="text-[11px] font-semibold text-[#7d8881]">{label}</span>
      <input type={type} value={value} onChange={(e) => onChange(e.target.value)} className="mt-1.5 block w-full bg-transparent text-sm font-bold outline-none" />
    </label>
  );
}

function ExportHistory({ items }: { items: { format: string; count: number; at: string }[] }) {
  return (
    <section className="overflow-hidden rounded-2xl border border-[#e0e5e2] bg-white">
      <div className="border-b border-[#e6eae7] p-5">
        <h2 className="font-bold">내보내기 기록</h2>
        <p className="mt-1 text-xs text-[#6b756e]">현재 브라우저 세션에서 내려받은 파일입니다.</p>
      </div>
      {items.length ? items.map((item, index) => (
        <div key={`${item.at}-${index}`} className="flex items-center justify-between border-b border-[#edf0ee] px-5 py-4 last:border-0">
          <span className="font-bold">{item.format}</span>
          <span className="text-sm">{item.count}건</span>
          <span className="text-xs text-[#6b756e]">{item.at}</span>
        </div>
      )) : <p className="p-12 text-center text-sm text-[#7a847d]">아직 내보낸 파일이 없습니다.</p>}
    </section>
  );
}

function EmptyFeature({ title }: { title: string }) {
  return (
    <section className="rounded-2xl border border-[#e0e5e2] bg-white p-12 text-center">
      <h2 className="text-lg font-bold">{title}</h2>
      <p className="mt-2 text-sm text-[#6b756e]">회사 계정·권한 데이터 연결 단계에서 활성화됩니다.</p>
    </section>
  );
}
