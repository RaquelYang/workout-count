import type { NextConfig } from "next";

const isGitHubPagesBuild = process.env.GITHUB_PAGES === "true";
const basePath = isGitHubPagesBuild ? "/workout-count" : "";

const nextConfig: NextConfig = {
  ...(isGitHubPagesBuild ? { basePath, assetPrefix: `${basePath}/`, trailingSlash: true } : {}),
  env: {
    NEXT_PUBLIC_BASE_PATH: basePath,
  },
};

export default nextConfig;
