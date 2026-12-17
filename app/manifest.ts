import type { MetadataRoute } from "next";
export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "MealWise",
    short_name: "MealWise",
    description: "Plan better. Eat well.",
    start_url: "/",
    display: "standalone",
    background_color: "#f7f8f5",
    theme_color: "#f7f8f5",
    icons: [
      { src: "/icons/mealwise-192.png", sizes: "192x192", type: "image/png", purpose: "any" },
      { src: "/icons/mealwise-512.png", sizes: "512x512", type: "image/png", purpose: "any maskable" }
    ]
  };
}
