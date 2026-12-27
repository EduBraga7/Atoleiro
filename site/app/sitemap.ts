import type { MetadataRoute } from "next";
import { SITE } from "@/dados/jogo";

export default function sitemap(): MetadataRoute.Sitemap {
  return [{ url: SITE }];
}
