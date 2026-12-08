// API 호출. 토큰은 탭을 닫으면 사라지는 sessionStorage 에 둔다.
// access 가 만료되면(401) refresh 로 한 번 다시 받아 재시도하고, 그래도 안 되면 로그인 화면으로.

const ACCESS = "saju_admin_access";
const REFRESH = "saju_admin_refresh";

export class ApiError extends Error {
  constructor(public status: number, public code: string, message: string) {
    super(message);
  }
}

export function saveTokens(t: { access_token: string; refresh_token: string }) {
  sessionStorage.setItem(ACCESS, t.access_token);
  sessionStorage.setItem(REFRESH, t.refresh_token);
}

export function clearTokens() {
  sessionStorage.removeItem(ACCESS);
  sessionStorage.removeItem(REFRESH);
}

export function hasToken() {
  return typeof window !== "undefined" && !!sessionStorage.getItem(ACCESS);
}

let refreshing: Promise<boolean> | null = null;

async function tryRefresh(): Promise<boolean> {
  const rt = sessionStorage.getItem(REFRESH);
  if (!rt) return false;
  // 여러 요청이 동시에 401 을 받아도 refresh 는 한 번만(이미 쓴 refresh 를 또 보내면 서버가 모든 토큰을 끊는다)
  refreshing ??= fetch("/api/v1/auth/refresh", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ refresh_token: rt }),
  })
    .then(async (r) => {
      if (!r.ok) return false;
      saveTokens(await r.json());
      return true;
    })
    .catch(() => false)
    .finally(() => {
      refreshing = null;
    });
  return refreshing;
}

// 운영 서버에서는 /admin 아래에 있다(next.config.ts)
const BASE = process.env.NEXT_PUBLIC_BASE_PATH ?? "";

function toLogin() {
  clearTokens();
  if (!location.pathname.startsWith(`${BASE}/login`)) location.href = `${BASE}/login/?expired=1`;
}

export async function api<T = unknown>(path: string, init: RequestInit & { json?: unknown } = {}, retried = false): Promise<T> {
  const headers = new Headers(init.headers);
  const token = sessionStorage.getItem(ACCESS);
  if (token) headers.set("Authorization", `Bearer ${token}`);
  let body = init.body;
  if (init.json !== undefined) {
    headers.set("Content-Type", "application/json");
    body = JSON.stringify(init.json);
  }
  let r: Response;
  try {
    r = await fetch(`/api/v1${path}`, { ...init, headers, body });
  } catch {
    throw new ApiError(0, "NETWORK", "서버에 연결하지 못했어요. 잠시 뒤 다시 시도해 주세요.");
  }
  if (r.status === 401 && token && !retried) {
    if (await tryRefresh()) return api<T>(path, init, true);
    toLogin();
  }
  if (r.status === 204) return undefined as T;
  const data = await r.json().catch(() => null);
  if (!r.ok) {
    const e = data?.error;
    throw new ApiError(r.status, e?.code ?? "HTTP_ERROR", e?.message ?? `요청이 실패했어요 (${r.status})`);
  }
  return data as T;
}
