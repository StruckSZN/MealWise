import type { Metadata, Viewport } from "next";
import ServiceWorkerRegister from "@/components/service-worker-register";
import AppHomeButton from "@/components/app-home-button";
import "./globals.css";

export const metadata: Metadata = {
  title: "MealWise — Plan better. Eat well.",
  description: "A practical meal planning workspace for households and nutrition-minded people.",
  applicationName: "MealWise",
  appleWebApp: { capable: true, statusBarStyle: "default", title: "MealWise" },
  icons: {
    icon: [
      { url: "/icons/mealwise-192.png", sizes: "192x192", type: "image/png" },
      { url: "/icons/mealwise-512.png", sizes: "512x512", type: "image/png" }
    ],
    apple: [{ url: "/icons/mealwise-180.png", sizes: "180x180", type: "image/png" }]
  }
};

export const viewport: Viewport = {
  themeColor: "#f7f8f5",
  width: "device-width",
  initialScale: 1
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>
        <AppHomeButton />
        {children}
        <ServiceWorkerRegister />
      </body>
    </html>
  );
}
