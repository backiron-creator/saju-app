import type { NextConfig } from "next";

// 브라우저는 운영자 웹 주소의 /api/... 로 부르고, Next 가 API 서버로 넘긴다.
// 같은 주소로 보이므로 API 서버에 CORS 설정이 필요 없다.
const API_URL = process.env.SAJU_API_URL ?? "http://localhost:8000";

const config: NextConfig = {
  async rewrites() {
    return [{ source: "/api/:path*", destination: `${API_URL}/api/:path*` }];
  },
  async headers() {
    return [
      {
        source: "/:path*",
        headers: [
          { key: "X-Frame-Options", value: "DENY" },
          { key: "Referrer-Policy", value: "no-referrer" },
          { key: "X-Robots-Tag", value: "noindex, nofollow" },
        ],
      },
    ];
  },
};

export default config;
