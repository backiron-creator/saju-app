import type { NextConfig } from "next";

// 두 가지로 쓴다.
// 1) 개발(npm run dev): 브라우저는 운영자 웹 주소의 /api/... 로 부르고, Next 가 SAJU_API_URL 로 넘긴다.
// 2) 운영(ADMIN_EXPORT=1 npm run build): 정적 파일로 내보내 API 서버가 같은 주소의 /admin 아래로 내보낸다
//    (server/Dockerfile). 같은 주소라 /api/... 가 그대로 API 로 가므로 넘겨 줄 필요도, CORS 도 없다.
const API_URL = process.env.SAJU_API_URL ?? "http://localhost:8000";
const EXPORT = process.env.ADMIN_EXPORT === "1";
export const BASE_PATH = EXPORT ? "/admin" : "";

const securityHeaders = [
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Referrer-Policy", value: "no-referrer" },
  { key: "X-Robots-Tag", value: "noindex, nofollow" },
];

const config: NextConfig = EXPORT
  ? {
      output: "export",
      basePath: BASE_PATH,
      trailingSlash: true, // /admin/users/ → users/index.html (API 서버가 그대로 내보냄)
      env: { NEXT_PUBLIC_BASE_PATH: BASE_PATH },
    }
  : {
      env: { NEXT_PUBLIC_BASE_PATH: "" },
      async rewrites() {
        return [{ source: "/api/:path*", destination: `${API_URL}/api/:path*` }];
      },
      async headers() {
        return [{ source: "/:path*", headers: securityHeaders }];
      },
    };

export default config;
